import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:flutter_web_plugins/flutter_web_plugins.dart';
import 'package:web/web.dart' as web;

import 'src/shared_models.dart';
import 'xue_hua_navite_accept_sharing_platform_interface.dart';

/// A Web implementation of [XueHuaNaviteAcceptSharingPlatform] supporting the
/// PWA Web Share Target API (both GET query parameters and POST multipart files
/// forwarded via `BroadcastChannel` or `window.postMessage` / Service Worker).
class XueHuaNaviteAcceptSharingWeb extends XueHuaNaviteAcceptSharingPlatform {
  /// Constructs a [XueHuaNaviteAcceptSharingWeb].
  XueHuaNaviteAcceptSharingWeb() {
    _initListeners();
  }

  /// Registers this class as the default instance of
  /// [XueHuaNaviteAcceptSharingPlatform].
  static void registerWith(Registrar registrar) {
    XueHuaNaviteAcceptSharingPlatform.instance = XueHuaNaviteAcceptSharingWeb();
  }

  static const String _channelName = 'xue_hua_navite_accept_sharing';
  static const String _requestInitialType = 'xue_hua_request_initial_sharing';
  static const Duration _swHandshakeTimeout = Duration(milliseconds: 150);

  late final StreamController<SharedPayload> _controller =
      StreamController<SharedPayload>.broadcast(
        onListen: _flushPendingStreamPayloads,
      );
  final List<SharedPayload> _pendingStreamPayloads = <SharedPayload>[];
  final List<String> _createdObjectUrls = <String>[];
  web.BroadcastChannel? _broadcastChannel;
  SharedPayload? _initialPayload;
  bool _initialSettled = false;
  bool _initialCleared = false;
  Completer<SharedPayload?>? _pendingInitialCompleter;
  Future<SharedPayload?>? _inFlightInitialRequest;

  void _flushPendingStreamPayloads() {
    if (!_controller.hasListener || _pendingStreamPayloads.isEmpty) {
      return;
    }
    final queued = List<SharedPayload>.from(_pendingStreamPayloads);
    _pendingStreamPayloads.clear();
    for (final payload in queued) {
      _controller.add(payload);
    }
  }

  void _handleIncomingPayload(SharedPayload payload) {
    if (!_initialSettled && !_initialCleared) {
      _initialPayload ??= payload;
      final completer = _pendingInitialCompleter;
      if (completer != null && !completer.isCompleted) {
        completer.complete(_initialPayload);
      }
      if (_controller.hasListener) {
        _controller.add(payload);
      }
      return;
    }

    if (_controller.hasListener) {
      _controller.add(payload);
    } else {
      _pendingStreamPayloads.add(payload);
    }
  }

  void _handleRawMessage(JSAny? data, {required bool requireChannel}) {
    if (data == null) {
      return;
    }
    final dartObj = data.dartify();
    if (dartObj is! Map) {
      return;
    }
    final map = dartObj.cast<Object?, Object?>();
    final channel = map['channel'];
    if (requireChannel) {
      if (channel != _channelName) {
        return;
      }
    } else if (channel != null && channel != _channelName) {
      return;
    }

    // Ignore our own outbound handshake request if echoed back.
    if (map['type'] == _requestInitialType) {
      return;
    }

    final payload = _parsePayloadMap(map);
    if (payload != null && payload.isNotEmpty) {
      _handleIncomingPayload(payload);
    } else if (channel == _channelName) {
      // Explicit empty acknowledgment from Service Worker ends handshake early.
      final completer = _pendingInitialCompleter;
      if (completer != null && !completer.isCompleted) {
        completer.complete(_initialPayload);
      }
    }
  }

  void _initListeners() {
    try {
      _broadcastChannel = web.BroadcastChannel(_channelName);
      _broadcastChannel!.onmessage = (web.MessageEvent event) {
        _handleRawMessage(event.data, requireChannel: false);
      }.toJS;
    } catch (_) {
      // BroadcastChannel may not be supported in some restricted contexts.
    }

    web.window.addEventListener(
      'message',
      (web.Event event) {
        if (event.isA<web.MessageEvent>()) {
          final messageEvent = event as web.MessageEvent;
          _handleRawMessage(messageEvent.data, requireChannel: true);
        }
      }.toJS,
    );

    try {
      final swContainer = web.window.navigator.serviceWorker;
      swContainer.addEventListener(
        'message',
        (web.Event event) {
          if (event.isA<web.MessageEvent>()) {
            final messageEvent = event as web.MessageEvent;
            _handleRawMessage(messageEvent.data, requireChannel: false);
          }
        }.toJS,
      );
    } catch (_) {
      // ServiceWorker is unavailable in insecure contexts or restricted browsers.
    }
  }

  SharedPayload? _parsePayloadMap(Map<Object?, Object?> map) {
    final rawItems = map['items'];
    final items = <SharedMediaItem>[];
    if (rawItems is List) {
      for (final raw in rawItems) {
        if (raw is Map) {
          final itemMap = raw.cast<Object?, Object?>();
          final rawBlob = itemMap['blob'];
          String content = (itemMap['content'] ?? itemMap['path'] ?? '')
              .toString();
          String? fileName = itemMap['fileName']?.toString();
          String? mimeType = itemMap['mimeType']?.toString();
          int? fileSize;
          final rawSize = itemMap['fileSize'];
          if (rawSize is num) {
            fileSize = rawSize.toInt();
          }

          Uint8List? bytes;
          final rawBytes = itemMap['bytes'];
          if (rawBytes is Uint8List) {
            bytes = rawBytes;
          } else if (rawBytes is ByteBuffer) {
            bytes = rawBytes.asUint8List();
          } else if (rawBytes is List<int>) {
            bytes = Uint8List.fromList(rawBytes);
          }

          final jsBlob = rawBlob?.jsify();
          if (jsBlob != null && jsBlob.isA<web.Blob>()) {
            final blob = jsBlob as web.Blob;
            final url = web.URL.createObjectURL(blob);
            _createdObjectUrls.add(url);
            content = url;
            fileSize ??= blob.size;
            if (mimeType == null || mimeType.isEmpty) {
              mimeType = blob.type;
            }
            if (blob.isA<web.File>()) {
              final webFile = blob as web.File;
              fileName ??= webFile.name;
            }
          }

          final type = SharedItemType.fromString(
            itemMap['type']?.toString(),
            mimeType: mimeType,
            content: content,
          );
          items.add(
            SharedMediaItem(
              type: type,
              content: content,
              fileName: fileName,
              mimeType: mimeType,
              fileSize: fileSize,
              bytes: bytes,
            ),
          );
        }
      }
    }

    final text = map['text']?.toString();
    final subject = (map['subject'] ?? map['title'])?.toString();
    if (items.isEmpty && text != null && text.trim().isNotEmpty) {
      items.add(
        SharedMediaItem(
          type: SharedItemType.infer(content: text),
          content: text,
          mimeType: 'text/plain',
          extra: subject != null ? <String, dynamic>{'subject': subject} : null,
        ),
      );
    }

    final payload = SharedPayload(items: items, text: text, subject: subject);
    return payload.isNotEmpty ? payload : null;
  }

  SharedPayload? _parseUrlQueryParams() {
    final uri = Uri.tryParse(web.window.location.href);
    if (uri == null || uri.queryParameters.isEmpty) {
      return null;
    }
    final title =
        uri.queryParameters['title'] ?? uri.queryParameters['subject'];
    final text = uri.queryParameters['text'];
    final sharedUrl = uri.queryParameters['url'];

    final items = <SharedMediaItem>[];
    if (text != null && text.trim().isNotEmpty) {
      items.add(
        SharedMediaItem(
          type: SharedItemType.infer(content: text),
          content: text,
          mimeType: 'text/plain',
          extra: title != null ? <String, dynamic>{'subject': title} : null,
        ),
      );
    }
    if (sharedUrl != null && sharedUrl.trim().isNotEmpty) {
      items.add(
        SharedMediaItem(
          type: SharedItemType.url,
          content: sharedUrl,
          mimeType: 'text/uri-list',
          extra: title != null ? <String, dynamic>{'subject': title} : null,
        ),
      );
    }

    if (items.isEmpty) {
      return null;
    }
    return SharedPayload(items: items, text: text ?? sharedUrl, subject: title);
  }

  Future<SharedPayload?> _requestInitialFromServiceWorker(
    web.ServiceWorker controller,
  ) async {
    final completer = Completer<SharedPayload?>();
    _pendingInitialCompleter = completer;
    try {
      controller.postMessage(
        <String, String>{
          'channel': _channelName,
          'type': _requestInitialType,
        }.jsify(),
      );
      await completer.future.timeout(
        _swHandshakeTimeout,
        onTimeout: () => _initialPayload,
      );
    } catch (_) {
      // Ignore if posting to the Service Worker fails.
    } finally {
      _initialSettled = true;
      _pendingInitialCompleter = null;
      _inFlightInitialRequest = null;
    }
    return _initialCleared ? null : _initialPayload;
  }

  @override
  Future<SharedPayload?> getInitialSharing() async {
    if (_initialCleared || _initialSettled) {
      return _initialPayload;
    }
    if (_inFlightInitialRequest != null) {
      return _inFlightInitialRequest!;
    }

    _initialPayload ??= _parseUrlQueryParams();
    if (_initialPayload != null) {
      _initialSettled = true;
      return _initialPayload;
    }

    web.ServiceWorker? swController;
    try {
      swController = web.window.navigator.serviceWorker.controller;
    } catch (_) {
      // ServiceWorker is unavailable in insecure contexts.
    }

    if (swController == null) {
      _initialSettled = true;
      return _initialPayload;
    }

    final request = _requestInitialFromServiceWorker(swController);
    _inFlightInitialRequest = request;
    return request;
  }

  @override
  Stream<SharedPayload> get onSharingReceived => _controller.stream;

  @override
  Future<void> clearInitialSharing() async {
    _initialCleared = true;
    _initialSettled = true;
    _initialPayload = null;
    final completer = _pendingInitialCompleter;
    if (completer != null && !completer.isCompleted) {
      completer.complete(null);
    }
  }

  @override
  Future<void> cleanupTempFiles() async {
    for (final url in _createdObjectUrls) {
      try {
        web.URL.revokeObjectURL(url);
      } catch (_) {}
    }
    _createdObjectUrls.clear();
  }
}
