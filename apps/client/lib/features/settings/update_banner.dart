import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import 'update_provider.dart';

class UpdateBanner extends ConsumerWidget {
  const UpdateBanner({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final version = ref.watch(
      updateControllerProvider.select(
        (state) => state.noticeVisible ? state.release?.version : null,
      ),
    );
    final l10n = AppLocalizations.of(context)!;
    final controller = ref.read(updateControllerProvider.notifier);
    return Column(
      children: [
        if (version != null)
          MaterialBanner(
            content: Text(l10n.updateNotice(version)),
            actions: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextButton(
                    onPressed: () {
                      controller.dismissNotice();
                      context.go('/settings?section=updates');
                    },
                    child: Text(l10n.updateViewUpdate),
                  ),
                  TextButton(
                    onPressed: controller.dismissNotice,
                    child: Text(l10n.updateDismiss),
                  ),
                ],
              ),
            ],
          )
        else
          const SizedBox.shrink(),
        Expanded(child: child),
      ],
    );
  }
}
