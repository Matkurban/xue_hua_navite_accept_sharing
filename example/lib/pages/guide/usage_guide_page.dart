import 'package:material_ui/material_ui.dart';

/// Concise per-platform sharing guide page.
class UsageGuidePage extends StatelessWidget {
  const UsageGuidePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('How to Test Sharing')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: const <Widget>[
          _PlatformGuideCard(
            icon: Icons.android,
            platform: 'Android',
            steps:
                '1. Select text, a link, or any file in another app and tap Share.\n'
                '2. Choose Accept Sharing Example from the system share sheet.\n'
                '3. Return to the Inbox tab to inspect the received items.',
          ),
          SizedBox(height: 12),
          _PlatformGuideCard(
            icon: Icons.phone_iphone,
            platform: 'iOS',
            steps:
                '1. Open Photos, Safari, or Files and tap the Share button.\n'
                '2. Select this app via its Share Extension or Open In.\n'
                '3. The app opens and displays the shared payload in Inbox.',
          ),
          SizedBox(height: 12),
          _PlatformGuideCard(
            icon: Icons.laptop_mac,
            platform: 'macOS',
            steps:
                '1. Right-click a file in Finder and choose Open With or Services.\n'
                '2. You can also share from the macOS Share menu when the Share Extension is enabled.\n'
                '3. Received items appear immediately in Inbox for both cold and warm starts.',
          ),
          SizedBox(height: 12),
          _PlatformGuideCard(
            icon: Icons.desktop_windows,
            platform: 'Windows',
            steps:
                '1. Right-click a file and use Send to or Open with this app.\n'
                '2. Or launch the executable with a file path or --text "hello".\n'
                '3. Warm-start invocations forward automatically via WM_COPYDATA.',
          ),
          SizedBox(height: 12),
          _PlatformGuideCard(
            icon: Icons.terminal,
            platform: 'Linux',
            steps:
                '1. Right-click a file and choose Open With this app.\n'
                '2. Or run the app from terminal with file paths, URLs, or --text "hello".\n'
                '3. Secondary launches forward into the running instance automatically.',
          ),
          SizedBox(height: 12),
          _PlatformGuideCard(
            icon: Icons.public,
            platform: 'Web (PWA)',
            steps:
                '1. Open the app with query parameters such as ?text=hello&url=https://flutter.dev.\n'
                '2. For installed PWAs, configure Web Share Target in manifest.json and Service Worker.\n'
                '3. Shared payloads arrive in Inbox via URL query or BroadcastChannel.',
          ),
        ],
      ),
    );
  }
}

class _PlatformGuideCard extends StatelessWidget {
  const _PlatformGuideCard({
    required this.icon,
    required this.platform,
    required this.steps,
  });

  final IconData icon;
  final String platform;
  final String steps;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(icon, color: theme.colorScheme.primary),
                const SizedBox(width: 10),
                Text(platform, style: theme.textTheme.titleMedium),
              ],
            ),
            const SizedBox(height: 8),
            Text(steps, style: theme.textTheme.bodyMedium),
          ],
        ),
      ),
    );
  }
}
