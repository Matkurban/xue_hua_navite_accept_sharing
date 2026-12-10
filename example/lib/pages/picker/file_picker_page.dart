import 'package:material_ui/material_ui.dart';
import 'package:signal_wire/signal_wire.dart';
import 'package:xue_hua_adaptive_sliding_layout/xue_hua_adaptive_sliding_layout.dart';
import 'package:xue_hua_file_operations/xue_hua_file_operations.dart';

import '../../services/sharing_service.dart';
import '../../widgets/empty_state_view.dart';
import '../../widgets/file_meta_tile.dart';
import '../../widgets/status_banner.dart';

/// Page demonstrating local file selection and inspection via xue_hua_file_operations.
class FilePickerPage extends StatelessWidget {
  const FilePickerPage({super.key});

  void _openPickedDetail(BuildContext context, int index) {
    final AdaptiveRouter router = AdaptiveRouter.of(context);
    final String target = '/picker/$index';
    if (router.location.value.startsWith('/picker/')) {
      router.pushReplacementNamed(target);
    } else {
      router.pushNamed(target);
    }
  }

  void _showFeedback(BuildContext context, String message) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final SharingService service = Wire.find<SharingService>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Local File Picker'),
        actions: <Widget>[
          IconButton(
            icon: const Icon(Icons.clear_all),
            tooltip: 'Clear Picked Files',
            onPressed: service.clearPickedFiles,
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: SignalBuilder(
          builder: (BuildContext context) {
            final List<PlatformFile> files = service.pickedFiles.value;
            final String status = service.pickerStatus.value;
            final bool busy = service.isBusy.value;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  children: <Widget>[
                    FilledButton.icon(
                      onPressed: busy ? null : service.pickSingleFile,
                      icon: const Icon(Icons.insert_drive_file_outlined),
                      label: const Text('Pick Single File'),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: busy ? null : service.pickMultipleFiles,
                      icon: const Icon(Icons.file_copy_outlined),
                      label: const Text('Pick Multiple Files'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                StatusBanner(
                  message: status,
                  prefix: '',
                  icon: Icons.folder_open_outlined,
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: files.isEmpty
                      ? const EmptyStateView(
                          icon: Icons.upload_file_outlined,
                          title: 'No Files Picked',
                          description:
                              'Choose one or more files from your device to inspect their '
                              'name, size, local path, or open them directly.',
                        )
                      : ListView.separated(
                          itemCount: files.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 8),
                          itemBuilder: (BuildContext context, int index) {
                            final PlatformFile file = files[index];
                            final String pathLabel =
                                file.path ?? file.identifier ?? '(in-memory)';
                            return FileMetaTile(
                              icon: Icons.description_outlined,
                              title: file.name,
                              subtitle:
                                  '${formatFileSize(file.size)} · $pathLabel',
                              trailing: IconButton(
                                icon: const Icon(Icons.open_in_new),
                                tooltip: 'Open File',
                                onPressed: () async {
                                  final String msg = await service
                                      .openLocalFile(
                                        path: file.path,
                                        identifier: file.identifier,
                                      );
                                  if (context.mounted) {
                                    _showFeedback(context, msg);
                                  }
                                },
                              ),
                              onTap: () => _openPickedDetail(context, index),
                            );
                          },
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
