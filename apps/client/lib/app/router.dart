import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/chat/workbench_screen.dart';
import '../features/settings/settings_screen.dart';
import 'startup_screen.dart';
import 'tokens.dart';

GoRouter createQingluanRouter() {
  return GoRouter(
    initialLocation: '/startup',
    overridePlatformDefaultLocation: true,
    routes: [
      GoRoute(
        path: '/startup',
        pageBuilder: (context, state) => NoTransitionPage(
          key: state.pageKey,
          child: StartupScreen(onReady: () => context.go('/')),
        ),
      ),
      GoRoute(
        path: '/',
        pageBuilder: (context, state) => NoTransitionPage<void>(
          key: state.pageKey,
          child: const WorkbenchScreen(),
        ),
        // 设置覆盖工作台，返回时复用已布局的对话和原来的滚动位置。
        routes: [GoRoute(path: 'settings', pageBuilder: _settingsPage)],
      ),
    ],
  );
}

Page<void> _settingsPage(BuildContext context, GoRouterState state) {
  final child = SettingsScreen(
    initialSection: state.uri.queryParameters['section'] ?? 'preferences',
    initialModel: state.uri.queryParameters['model'],
  );
  if (MediaQuery.disableAnimationsOf(context)) {
    return NoTransitionPage<void>(key: state.pageKey, child: child);
  }
  return CustomTransitionPage<void>(
    key: state.pageKey,
    transitionDuration: QingluanMotion.standard,
    reverseTransitionDuration: QingluanMotion.standard,
    transitionsBuilder: (context, animation, _, page) => FadeTransition(
      opacity: animation.drive(CurveTween(curve: QingluanMotion.easing)),
      child: page,
    ),
    child: child,
  );
}
