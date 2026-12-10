import 'package:material_ui/material_ui.dart';
import 'package:signal_wire/signal_wire.dart';
import 'package:xue_hua_adaptive_sliding_layout/xue_hua_adaptive_sliding_layout.dart';
import 'package:xue_hua_navite_accept_sharing/xue_hua_navite_accept_sharing.dart';

import '../../services/sharing_service.dart';
import '../../widgets/empty_state_view.dart';
import '../../widgets/file_meta_tile.dart';
import '../../widgets/status_banner.dart';

/// Main inbox page displaying received shared text, URLs, and files.
class InboxPage extends StatelessWidget {
  const InboxPage({super.key});

  void _openItemDetail(BuildContext context, int index) {
    final AdaptiveRouter router = AdaptiveRouter.of(context);
    final String target = '/inbox/$index';
    if (router.location.value.startsWith('/inbox/')) {
      router.pushReplacementNamed(target);
    } else {
      router.pushNamed(target);
    }
  }

  @override
  Widget build(BuildContext context) {
    final SharingService service = Wire.find<SharingService>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Accept Sharing Example'),
        actions: <Widget>[
          IconButton(
            key: const Key('clearCleanupButton'),
            icon: const Icon(Icons.delete_outline),
            tooltip: 'Clear & Cleanup Temp Files',
            onPressed: service.clearAndCleanup,
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: SignalBuilder(
          builder: (BuildContext context) {
            final SharedPayload? payload = service.latestPayload.value;
            final String status = service.statusMessage.value;
            final int count = service.itemCount.value;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                StatusBanner(
                  message: status,
                  textKey: const Key('statusText'),
                  icon: count > 0
                      ? Icons.mark_email_read_outlined
                      : Icons.inbox_outlined,
                ),
                const SizedBox(height: 12),
                if (payload?.subject != null &&
                    payload!.subject!.trim().isNotEmpty) ...<Widget>[
                  Text(
                    'Subject: ${payload.subject}',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 4),
                ],
                if (payload?.text != null &&
                    payload!.text!.trim().isNotEmpty) ...<Widget>[
                  Text(
                    'Text: ${payload.text}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 8),
                ],
                if (count > 0) ...<Widget>[
                  Text(
                    'Received Items ($count)',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 8),
                ],
                Expanded(
                  child: payload == null || payload.items.isEmpty
                      ? const EmptyStateView(
                          icon: Icons.move_to_inbox_outlined,
                          title: 'No Shared Content Yet',
                          description:
                              'Share any text, link, image, video, audio, or file '
                              'from another app to this app to inspect it here.\n\n'
                              'Tap the Guide tab to see how to trigger sharing on each platform.',
                          descriptionKey: Key('emptyHint'),
                        )
                      : ListView.separated(
                          itemCount: payload.items.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 8),
                          itemBuilder: (BuildContext context, int index) {
                            final SharedMediaItem item = payload.items[index];
                            final String title =
                                item.fileName ?? item.content;
                            final String subtitle =
                                '${item.type.name} · '
                                '${item.mimeType ?? "unknown"} · '
                                '${formatFileSize(item.fileSize)}\n'
                                '${item.content}';
                            return FileMetaTile(
                              icon: iconForSharedItemType(item.type),
                              title: title,
                              subtitle: subtitle,
                              onTap: () => _openItemDetail(context, index),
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
