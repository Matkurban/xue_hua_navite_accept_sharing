import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:signal_wire/signal_wire.dart';
import 'package:xue_hua_file_operations/xue_hua_file_operations.dart';
import 'package:xue_hua_navite_accept_sharing/xue_hua_navite_accept_sharing.dart';

/// Global service managing incoming shared payloads and local file operations.
class SharingService extends WireService {
  SharingService({
    XueHuaNaviteAcceptSharing? sharingPlugin,
    XueHuaFileOperations? fileOperations,
  }) : _sharingPlugin = sharingPlugin ?? const XueHuaNaviteAcceptSharing(),
       _fileOperations = fileOperations ?? XueHuaFileOperations.instance;

  final XueHuaNaviteAcceptSharing _sharingPlugin;
  final XueHuaFileOperations _fileOperations;

  late final FlutterSignal<SharedPayload?> latestPayload;
  late final FlutterSignal<String> statusMessage;
  late final FlutterComputed<int> itemCount;

  late final ListSignal<PlatformFile> pickedFiles;
  late final FlutterSignal<String> pickerStatus;
  late final FlutterSignal<bool> isBusy;

  StreamSubscription<SharedPayload>? _subscription;
  bool _closed = false;

  @override
  void onInit() {
    super.onInit();
    latestPayload = createSignal<SharedPayload?>(null);
    statusMessage = createSignal<String>('Waiting for shared text or files...');
    itemCount = createComputed<int>(
      () => latestPayload.value?.items.length ?? 0,
    );

    pickedFiles = createListSignal<PlatformFile>(<PlatformFile>[]);
    pickerStatus = createSignal<String>(
      'Tap a button above to pick one or more local files.',
    );
    isBusy = createSignal<bool>(false);

    autoDispose(() {
      _closed = true;
      _subscription?.cancel();
      _subscription = null;
    });

    unawaited(_initSharingListener());
  }

  Future<void> _initSharingListener() async {
    try {
      SharedPayload? initial;
      for (var i = 0; i < 10; i++) {
        if (_closed) return;
        initial = await _sharingPlugin.getInitialSharing();
        if (initial != null && initial.isNotEmpty) {
          break;
        }
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }

      if (_closed) return;
      final coldStart = initial;
      if (coldStart != null && coldStart.isNotEmpty) {
        latestPayload.value = coldStart;
        statusMessage.value =
            'Received initial sharing (${coldStart.items.length} item(s))';
        await _sharingPlugin.clearInitialSharing();
      }
    } catch (e) {
      if (_closed) return;
      statusMessage.value = 'Failed to fetch initial sharing: $e';
    }

    if (_closed) return;
    try {
      _subscription = _sharingPlugin.onSharingReceived.listen(
        (SharedPayload payload) {
          if (_closed) return;
          latestPayload.value = payload;
          statusMessage.value =
              'Received real-time sharing (${payload.items.length} item(s))';
        },
        onError: (Object error) {
          if (_closed) return;
          statusMessage.value = 'Sharing stream error: $error';
        },
      );
    } catch (e) {
      if (_closed) return;
      statusMessage.value = 'Failed to subscribe sharing stream: $e';
    }
  }

  Future<void> clearAndCleanup() async {
    try {
      await _sharingPlugin.clearInitialSharing();
      await _sharingPlugin.cleanupTempFiles();
      if (_closed) return;
      latestPayload.value = null;
      statusMessage.value =
          'Cleared shared data and cleaned up temporary files.';
    } catch (e) {
      if (_closed) return;
      statusMessage.value = 'Cleanup failed: $e';
    }
  }

  Future<void> pickSingleFile() async {
    if (isBusy.value) return;
    isBusy.value = true;
    try {
      final PlatformFile? file = await _fileOperations.pickFile(
        withData: kIsWeb,
        dialogTitle: 'Select a file',
      );
      if (_closed) return;
      if (file == null) {
        pickerStatus.value = 'File selection cancelled.';
        return;
      }
      pickedFiles.value = <PlatformFile>[file];
      pickerStatus.value = 'Picked 1 file: ${file.name}';
    } on FileOperationsException catch (e) {
      if (_closed) return;
      pickerStatus.value = 'Pick failed (${e.code.name}): ${e.message}';
    } catch (e) {
      if (_closed) return;
      pickerStatus.value = 'Pick failed: $e';
    } finally {
      if (!_closed) {
        isBusy.value = false;
      }
    }
  }

  Future<void> pickMultipleFiles() async {
    if (isBusy.value) return;
    isBusy.value = true;
    try {
      final List<PlatformFile>? files = await _fileOperations.pickFiles(
        withData: kIsWeb,
        dialogTitle: 'Select files',
      );
      if (_closed) return;
      if (files == null || files.isEmpty) {
        pickerStatus.value = 'Multi-file selection cancelled.';
        return;
      }
      pickedFiles.value = List<PlatformFile>.from(files);
      pickerStatus.value = 'Picked ${files.length} file(s).';
    } on FileOperationsException catch (e) {
      if (_closed) return;
      pickerStatus.value = 'Pick failed (${e.code.name}): ${e.message}';
    } catch (e) {
      if (_closed) return;
      pickerStatus.value = 'Pick failed: $e';
    } finally {
      if (!_closed) {
        isBusy.value = false;
      }
    }
  }

  void clearPickedFiles() {
    pickedFiles.clear();
    pickerStatus.value = 'Cleared picked files.';
  }

  Future<String> openLocalFile({String? path, String? identifier}) async {
    try {
      await _fileOperations.openFile(path: path, identifier: identifier);
      return 'Opened file with system app.';
    } on FileOperationsException catch (e) {
      return 'Open failed (${e.code.name}): ${e.message}';
    } catch (e) {
      return 'Open failed: $e';
    }
  }

  Future<String> openSharedFile(SharedMediaItem item) {
    return openLocalFile(
      path: kIsWeb ? null : item.content,
      identifier: kIsWeb ? item.content : null,
    );
  }

  Future<String> saveLocalFile({
    required String fileName,
    String? sourcePath,
    Uint8List? bytes,
  }) async {
    try {
      final SaveFileResult? result = await _fileOperations.saveFile(
        fileName: fileName,
        sourcePath: kIsWeb ? null : sourcePath,
        bytes: (kIsWeb || sourcePath == null) ? bytes : null,
        dialogTitle: 'Save file as',
      );
      if (result == null) {
        return 'Save cancelled.';
      }
      final String target = result.path ?? result.name;
      return 'Saved to: $target';
    } on FileOperationsException catch (e) {
      return 'Save failed (${e.code.name}): ${e.message}';
    } catch (e) {
      return 'Save failed: $e';
    }
  }

  Future<String> saveSharedFile(SharedMediaItem item) async {
    final String fileName = item.fileName ?? 'shared_file';
    final String? sourcePath =
        (!kIsWeb && item.isFile && item.content.isNotEmpty)
        ? item.content
        : null;
    return saveLocalFile(
      fileName: fileName,
      sourcePath: sourcePath,
      bytes: item.bytes,
    );
  }
}
