import 'package:material_ui/material_ui.dart';
import 'package:xue_hua_adaptive_sliding_layout/xue_hua_adaptive_sliding_layout.dart';

/// Adaptive navigation shell: NavigationBar on compact widths, NavigationRail on medium/expanded.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.shell, required this.child});

  final AdaptiveShellState shell;
  final Widget child;

  static const List<({IconData icon, IconData selectedIcon, String label})>
  _destinations = <({IconData icon, IconData selectedIcon, String label})>[
    (
      icon: Icons.inbox_outlined,
      selectedIcon: Icons.inbox,
      label: 'Inbox',
    ),
    (
      icon: Icons.folder_open_outlined,
      selectedIcon: Icons.folder_open,
      label: 'Files',
    ),
    (
      icon: Icons.help_outline,
      selectedIcon: Icons.help,
      label: 'Guide',
    ),
  ];

  void _onSelect(int index) {
    if (index == shell.currentIndex) {
      shell.goBranch(index, initialLocation: true);
      return;
    }
    shell.goBranch(index);
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    if (shell.isCompact) {
      return Scaffold(
        body: child,
        bottomNavigationBar: NavigationBar(
          selectedIndex: shell.currentIndex,
          onDestinationSelected: _onSelect,
          destinations: <NavigationDestination>[
            for (final item in _destinations)
              NavigationDestination(
                icon: Icon(item.icon),
                selectedIcon: Icon(item.selectedIcon),
                label: item.label,
              ),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: colors.surfaceContainerHighest,
      body: Row(
        children: <Widget>[
          NavigationRail(
            selectedIndex: shell.currentIndex,
            onDestinationSelected: _onSelect,
            backgroundColor: colors.surfaceContainerHighest,
            labelType: NavigationRailLabelType.all,
            destinations: <NavigationRailDestination>[
              for (final item in _destinations)
                NavigationRailDestination(
                  icon: Icon(item.icon),
                  selectedIcon: Icon(item.selectedIcon),
                  label: Text(item.label),
                ),
            ],
          ),
          Expanded(child: child),
        ],
      ),
    );
  }
}
