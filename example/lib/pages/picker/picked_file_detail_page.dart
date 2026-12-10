import 'package:material_ui/material_ui.dart';
import 'package:signal_wire/signal_wire.dart';
import 'package:xue_hua_file_operations/xue_hua_file_operations.dart';

import '../../services/sharing_service.dart';
import '../../widgets/detail_row.dart';
import '../../widgets/empty_state_view.dart';
import '../../widgets/file_meta_tile.dart';

/// Detail page for a picked [PlatformFile].
class PickedFileDetailPage extends StatelessWidget {
  const PickedFileDetailPage({super.key, required this.index});

  final int index;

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
      appBar: AppBar(title: Text('Picked File #${index + 1}')),
      body: SignalBuilder(
        builder: (BuildContext context) {
          final List<PlatformFile> files = service.pickedFiles.value;
          if (index < 0 || index >= files.length) {
            return const EmptyStateView(
              icon: Icons.search_off_outlined,
              title: 'File Not Found',
              description: 'The picked file list was cleared or updated.',
            );
          }

          final PlatformFile file = files[index];
          return ListView(
            padding: const EdgeInsets.all(16),
            children: <Widget>[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          const Icon(Icons.description_outlined, size: 28),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              file.name,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      DetailRow(label: 'File Name', value: file.name),
                      DetailRow(
                        label: 'File Size',
                        value: formatFileSize(file.size),
                      ),
                      DetailRow(label: 'Path', value: file.path ?? '-'),
                      DetailRow(
                        label: 'Identifier',
                        value: file.identifier ?? '-',
                      ),
                      DetailRow(
                        label: 'Bytes Loaded',
                        value: file.hasBytes
                            ? 'Yes (${file.bytes!.length} bytes)'
                            : 'No',
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: <Widget>[
                  FilledButton.icon(
                    onPressed: () async {
                      final String msg = await service.openLocalFile(
                        path: file.path,
                        identifier: file.identifier,
                      );
                      if (context.mounted) {
                        _showFeedback(context, msg);
                      }
                    },
                    icon: const Icon(Icons.open_in_new),
                    label: const Text('Open File'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final String msg = await service.saveLocalFile(
                        fileName: file.name,
                        sourcePath: file.path,
                        bytes: file.bytes,
                      );
                      if (context.mounted) {
                        _showFeedback(context, msg);
                      }
                    },
                    icon: const Icon(Icons.save_alt),
                    label: const Text('Save As'),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}
