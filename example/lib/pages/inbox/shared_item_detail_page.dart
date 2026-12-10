import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signal_wire/signal_wire.dart';
import 'package:xue_hua_navite_accept_sharing/xue_hua_navite_accept_sharing.dart';

import '../../services/sharing_service.dart';
import '../../widgets/detail_row.dart';
import '../../widgets/empty_state_view.dart';
import '../../widgets/file_meta_tile.dart';

/// Detail page for a single received [SharedMediaItem].
class SharedItemDetailPage extends StatelessWidget {
  const SharedItemDetailPage({super.key, required this.index});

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
      appBar: AppBar(title: Text('Shared Item #${index + 1}')),
      body: SignalBuilder(
        builder: (BuildContext context) {
          final List<SharedMediaItem> items =
              service.latestPayload.value?.items ?? const <SharedMediaItem>[];
          if (index < 0 || index >= items.length) {
            return const EmptyStateView(
              icon: Icons.search_off_outlined,
              title: 'Item Not Available',
              description: 'The shared item was cleared or no longer exists.',
            );
          }

          final SharedMediaItem item = items[index];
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
                          Icon(iconForSharedItemType(item.type), size: 28),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              item.fileName ?? item.type.name.toUpperCase(),
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      DetailRow(label: 'Type', value: item.type.name),
                      DetailRow(
                        label: 'MIME Type',
                        value: item.mimeType ?? '-',
                      ),
                      DetailRow(
                        label: 'File Size',
                        value: formatFileSize(item.fileSize),
                      ),
                      DetailRow(label: 'Content / Path', value: item.content),
                      if (item.bytes != null)
                        DetailRow(
                          label: 'In-Memory Bytes',
                          value: '${item.bytes!.length} bytes',
                        ),
                      if (item.extra != null && item.extra!.isNotEmpty)
                        DetailRow(label: 'Extra', value: item.extra.toString()),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: <Widget>[
                  if (item.isFile) ...<Widget>[
                    FilledButton.icon(
                      onPressed: () async {
                        final String msg = await service.openSharedFile(item);
                        if (context.mounted) {
                          _showFeedback(context, msg);
                        }
                      },
                      icon: const Icon(Icons.open_in_new),
                      label: const Text('Open File'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final String msg = await service.saveSharedFile(item);
                        if (context.mounted) {
                          _showFeedback(context, msg);
                        }
                      },
                      icon: const Icon(Icons.save_alt),
                      label: const Text('Save As'),
                    ),
                  ],
                  OutlinedButton.icon(
                    onPressed: () async {
                      await Clipboard.setData(
                        ClipboardData(text: item.content),
                      );
                      if (context.mounted) {
                        _showFeedback(context, 'Copied content to clipboard.');
                      }
                    },
                    icon: const Icon(Icons.copy),
                    label: const Text('Copy Content'),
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
