import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/runtime/runtime_api_client.dart';
import '../core/runtime/runtime_models.dart';
import '../core/runtime/runtime_providers.dart';
import '../features/session/session_provider.dart';
import '../features/workspace/workspace_provider.dart';
import '../l10n/generated/app_localizations.dart';
import 'theme.dart';
import 'tokens.dart';

class StartupScreen extends ConsumerStatefulWidget {
  const StartupScreen({super.key, required this.onReady});

  final VoidCallback onReady;

  @override
  ConsumerState<StartupScreen> createState() => _StartupScreenState();
}

class _StartupScreenState extends ConsumerState<StartupScreen> {
  RuntimeApiClient? _loadingApi;
  String? _sessionLoadError;

  @override
  void initState() {
    super.initState();
    ref.listenManual(runtimeControllerProvider, (previous, next) {
      if (!next.isConnected || previous?.isConnected == true) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_loadSessions());
      });
    }, fireImmediately: true);
  }

  Future<void> _loadSessions() async {
    final api = ref.read(runtimeApiProvider);
    if (api == null || _loadingApi == api) return;
    _loadingApi = api;
    if (_sessionLoadError != null) setState(() => _sessionLoadError = null);
    try {
      await Future.wait([
        ref.read(appearanceProvider.notifier).loaded,
        ref.read(workspacesProvider.notifier).refresh(),
        ref.read(sessionsProvider.notifier).refresh(),
      ]);
    } catch (error) {
      if (_isCurrent(api)) setState(() => _sessionLoadError = error.toString());
      return;
    } finally {
      if (_loadingApi == api) _loadingApi = null;
    }
    if (_isCurrent(api)) {
      final prefs = ref.read(appearanceProvider);
      ref
          .read(sessionsProvider.notifier)
          .setEmptyDraftDefaults(
            workspaceId: prefs.defaultWorkspaceId,
            assistantId: prefs.defaultAssistantId,
          );
      widget.onReady();
    }
  }

  bool _isCurrent(RuntimeApiClient api) =>
      mounted && ref.read(runtimeApiProvider) == api;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final surfaces = context.surfaces;
    final runtime = ref.watch(runtimeControllerProvider);
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    final sessionLoadFailed = runtime.isConnected && _sessionLoadError != null;
    final failed =
        sessionLoadFailed || runtime.phase == RuntimeConnectionPhase.error;
    final error = sessionLoadFailed ? _sessionLoadError : runtime.errorMessage;
    final message = switch (runtime.phase) {
      RuntimeConnectionPhase.starting => l10n.runtimeStartingBanner,
      RuntimeConnectionPhase.reconnecting => l10n.startupConnecting,
      RuntimeConnectionPhase.connected =>
        sessionLoadFailed
            ? l10n.startupSessionLoadFailed
            : l10n.startupLoadingSessions,
      RuntimeConnectionPhase.error => l10n.startupConnectionFailed,
    };
    final logo = Image.asset(
      theme.brightness == Brightness.dark
          ? 'assets/brand/logo-white.png'
          : 'assets/brand/logo.png',
      width: 112,
      height: 112,
      excludeFromSemantics: true,
    );

    return Scaffold(
      backgroundColor: surfaces.sheet,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(QingluanSpacing.xxl),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (reducedMotion)
                  logo
                else
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: 1),
                    duration: QingluanMotion.startup,
                    curve: QingluanMotion.easing,
                    builder: (context, progress, child) => Opacity(
                      opacity: progress,
                      child: Transform.translate(
                        offset: Offset(0, 10 * (1 - progress)),
                        child: child,
                      ),
                    ),
                    child: logo,
                  ),
                const SizedBox(height: QingluanSpacing.md),
                Text(l10n.appName, style: theme.textTheme.titleLarge),
                const SizedBox(height: QingluanSpacing.md),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    message,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: failed
                          ? theme.colorScheme.error
                          : surfaces.inkSecondary,
                    ),
                  ),
                ),
                const SizedBox(height: QingluanSpacing.lg),
                if (failed) ...[
                  FilledButton(
                    onPressed: sessionLoadFailed
                        ? _loadSessions
                        : () => ref
                              .read(runtimeControllerProvider.notifier)
                              .reconnect(),
                    child: Text(l10n.startupRetry),
                  ),
                  if (error != null && error.isNotEmpty)
                    ExpansionTile(
                      dense: true,
                      title: Text(l10n.startupErrorDetails),
                      childrenPadding: const EdgeInsets.all(QingluanSpacing.sm),
                      children: [SelectableText(error)],
                    ),
                ] else if (!reducedMotion)
                  const SizedBox(
                    width: 112,
                    child: LinearProgressIndicator(minHeight: 2),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
