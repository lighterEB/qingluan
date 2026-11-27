import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import 'composer.dart';

class LaunchPad extends StatelessWidget {
  const LaunchPad({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset(
                isDark
                    ? 'assets/brand/logo-white.png'
                    : 'assets/brand/logo.png',
                width: 48,
                height: 48,
              ),
              const SizedBox(height: 12),
              Text(
                l10n.appName,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: surfaces.ink,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                l10n.launchSubtitle,
                style: TextStyle(fontSize: 13, color: surfaces.inkMuted),
              ),
              const SizedBox(height: 24),
              const ChatComposer(),
            ],
          ),
        ),
      ),
    );
  }
}
