import 'package:material_ui/material_ui.dart';
import 'package:xue_hua_adaptive_sliding_layout/xue_hua_adaptive_sliding_layout.dart';

import '../pages/guide/usage_guide_page.dart';
import '../pages/inbox/inbox_page.dart';
import '../pages/inbox/shared_item_detail_page.dart';
import '../pages/picker/file_picker_page.dart';
import '../pages/picker/picked_file_detail_page.dart';
import '../shell/app_shell.dart';
import '../widgets/empty_state_view.dart';

/// Builds the application's declarative [AdaptiveRouter].
AdaptiveRouter createAppRouter() {
  return AdaptiveRouter(
    initialLocation: '/inbox',
    errorBuilder: (BuildContext context, AdaptiveRouteState state) {
      return Scaffold(
        appBar: AppBar(title: const Text('Page Not Found')),
        body: EmptyStateView(
          icon: Icons.error_outline,
          title: 'Route Not Found',
          description: 'No route matched ${state.uri}.',
        ),
      );
    },
    routes: <AdaptiveRouteBase>[
      AdaptiveShellRoute(
        builder: (
          BuildContext context,
          AdaptiveShellState shell,
          Widget child,
        ) {
          return AppShell(shell: shell, child: child);
        },
        placeholder: (BuildContext context) => const EmptyStateView(
          icon: Icons.touch_app_outlined,
          title: 'Select an Item',
          description: 'Tap any item on the left to inspect its details here.',
        ),
        branches: <AdaptiveBranch>[
          AdaptiveBranch(
            routes: <AdaptiveRoute>[
              AdaptiveRoute(
                path: '/inbox',
                name: 'inbox',
                title: (_) => 'Inbox',
                builder: (BuildContext context, AdaptiveRouteState state) {
                  return const InboxPage();
                },
                routes: <AdaptiveRoute>[
                  AdaptiveRoute(
                    path: ':index',
                    name: 'inbox-detail',
                    title: (AdaptiveRouteState state) {
                      final int idx =
                          int.tryParse(state.pathParameters['index'] ?? '') ??
                          0;
                      return 'Item #${idx + 1}';
                    },
                    builder: (BuildContext context, AdaptiveRouteState state) {
                      final int idx =
                          int.tryParse(state.pathParameters['index'] ?? '') ??
                          -1;
                      return SharedItemDetailPage(index: idx);
                    },
                  ),
                ],
              ),
            ],
          ),
          AdaptiveBranch(
            routes: <AdaptiveRoute>[
              AdaptiveRoute(
                path: '/picker',
                name: 'picker',
                title: (_) => 'Files',
                builder: (BuildContext context, AdaptiveRouteState state) {
                  return const FilePickerPage();
                },
                routes: <AdaptiveRoute>[
                  AdaptiveRoute(
                    path: ':index',
                    name: 'picker-detail',
                    title: (AdaptiveRouteState state) {
                      final int idx =
                          int.tryParse(state.pathParameters['index'] ?? '') ??
                          0;
                      return 'File #${idx + 1}';
                    },
                    builder: (BuildContext context, AdaptiveRouteState state) {
                      final int idx =
                          int.tryParse(state.pathParameters['index'] ?? '') ??
                          -1;
                      return PickedFileDetailPage(index: idx);
                    },
                  ),
                ],
              ),
            ],
          ),
          AdaptiveBranch(
            routes: <AdaptiveRoute>[
              AdaptiveRoute(
                path: '/guide',
                name: 'guide',
                title: (_) => 'Guide',
                builder: (BuildContext context, AdaptiveRouteState state) {
                  return const UsageGuidePage();
                },
              ),
            ],
          ),
        ],
      ),
    ],
  );
}

/// Shared router instance for the example application.
final AdaptiveRouter appRouter = createAppRouter();
