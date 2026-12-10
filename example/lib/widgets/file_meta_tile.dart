import 'package:material_ui/material_ui.dart';
import 'package:xue_hua_navite_accept_sharing/xue_hua_navite_accept_sharing.dart';

/// Formats a byte count into a concise human-readable string.
String formatFileSize(int? bytes) {
  if (bytes == null || bytes < 0) return '-';
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) {
    return '${(bytes / 1024).toStringAsFixed(1)} KB';
  }
  return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
}

/// Returns an icon matching a [SharedItemType].
IconData iconForSharedItemType(SharedItemType type) {
  switch (type) {
    case SharedItemType.text:
      return Icons.notes;
    case SharedItemType.url:
      return Icons.link;
    case SharedItemType.image:
      return Icons.image_outlined;
    case SharedItemType.video:
      return Icons.videocam_outlined;
    case SharedItemType.audio:
      return Icons.audiotrack_outlined;
    case SharedItemType.file:
      return Icons.insert_drive_file_outlined;
  }
}

/// Reusable list row displaying an item or file with icon, title, and metadata.
class FileMetaTile extends StatelessWidget {
  const FileMetaTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.trailing,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    return ListTile(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      tileColor: colors.surfaceContainerLow,
      leading: CircleAvatar(
        backgroundColor: colors.primaryContainer,
        foregroundColor: colors.onPrimaryContainer,
        child: Icon(icon, size: 20),
      ),
      title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis),
      trailing: trailing ?? const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}
