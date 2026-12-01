import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/runtime/runtime_providers.dart';
import '../l10n/generated/app_localizations.dart';
import 'router.dart';
import 'theme.dart';

class QingluanApp extends ConsumerStatefulWidget {
  const QingluanApp({super.key});

  @override
  ConsumerState<QingluanApp> createState() => _QingluanAppState();
}

class _QingluanAppState extends ConsumerState<QingluanApp> {
  late final _router = createQingluanRouter();

  @override
  void dispose() {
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
    );
  }
}
