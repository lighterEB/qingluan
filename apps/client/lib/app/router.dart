import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/chat/workbench_screen.dart';
import '../features/settings/settings_screen.dart';
import 'startup_screen.dart';
import 'tokens.dart';

const _fromStartup = 'from-startup';

GoRouter createQingluanRouter() {
  return GoRouter(
    initialLocation: '/startup',
    overridePlatformDefaultLocation: true,
    routes: [
      GoRoute(
        path: '/startup',
        pageBuilder: (context, state) => NoTransitionPage(
          key: state.pageKey,
          child: StartupScreen(
            onReady: () => context.go('/', extra: _fromStartup),
          ),
        ),
      ),
      GoRoute(
        path: '/',
        pageBuilder: (context, state) => _desktopPage(
          context,
          state,
          const WorkbenchScreen(),
          fromStartup: state.extra == _fromStartup,
        ),
      ),
      GoRoute(
        path: '/settings',
        pageBuilder: (context, state) => _desktopPage(
          context,
          state,
          SettingsScreen(
            initialSection:
                state.uri.queryParameters['section'] ?? 'preferences',
            initialModel: state.uri.queryParameters['model'],
          ),
        ),
      ),
    ],
  );
}

Page<void> _desktopPage(
  BuildContext context,
  GoRouterState state,
  Widget child, {
  bool fromStartup = false,
}) {
  if (fromStartup || MediaQuery.disableAnimationsOf(context)) {
    return NoTransitionPage<void>(key: state.pageKey, child: child);
  }
  return CustomTransitionPage<void>(
    key: state.pageKey,
    transitionDuration: QingluanMotion.standard,
    reverseTransitionDuration: QingluanMotion.standard,
    transitionsBuilder: (context, animation, _, page) => ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: FadeTransition(
        opacity: animation.drive(CurveTween(curve: QingluanMotion.easing)),
        child: page,
      ),
    ),
    child: child,
  );
}
