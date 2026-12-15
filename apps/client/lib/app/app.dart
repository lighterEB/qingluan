import 'dart:async';
import 'dart:ui' show AppExitResponse;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/runtime/runtime_interruption_dialog.dart';
import '../core/runtime/runtime_providers.dart';
import '../features/settings/update_banner.dart';
import '../features/settings/update_provider.dart';
import '../l10n/generated/app_localizations.dart';
import 'router.dart';
import 'theme.dart';
import 'windows_frame_theme.dart';

class QingluanApp extends ConsumerStatefulWidget {
  const QingluanApp({super.key});

  @override
  ConsumerState<QingluanApp> createState() => _QingluanAppState();
}

class _QingluanAppState extends ConsumerState<QingluanApp> {
  late final _router = createQingluanRouter();
  late final AppLifecycleListener _exitListener;
  Future<AppExitResponse>? _pendingExit;

  @override
  void initState() {
    super.initState();
    _exitListener = AppLifecycleListener(onExitRequested: _onExitRequested);
    if (kReleaseMode) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          unawaited(
            ref
                .read(updateControllerProvider.notifier)
                .checkForUpdates(notifyOnAvailable: true),
          );
        }
      });
    }
  }

  Future<AppExitResponse> _onExitRequested() => _pendingExit ??=
      _confirmAndExit().whenComplete(() => _pendingExit = null);

  Future<AppExitResponse> _confirmAndExit() async {
    final dialogContext =
        _router.routerDelegate.navigatorKey.currentState?.overlay?.context;
    if (dialogContext == null) return AppExitResponse.cancel;
    final exiting = await interruptRuntime(
      dialogContext,
      ref,
      RuntimeInterruption.exit,
    );
    return exiting ? AppExitResponse.exit : AppExitResponse.cancel;
  }

  @override
  void dispose() {
    _exitListener.dispose();
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appearance = ref.watch(appearanceProvider);
    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      onGenerateTitle: (context) => AppLocalizations.of(context)!.appName,
      locale: const Locale('zh', 'CN'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      themeMode: appearance.themeMode,
      theme: buildQingluanTheme(
        Brightness.light,
        compact: appearance.compactMode,
        chatFontSize: appearance.chatFontSize,
      ),
      darkTheme: buildQingluanTheme(
        Brightness.dark,
        compact: appearance.compactMode,
        chatFontSize: appearance.chatFontSize,
      ),
      routerConfig: _router,
      builder: (context, child) =>
          WindowsFrameTheme(child: UpdateBanner(child: child!)),
    );
  }
}
