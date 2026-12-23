import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/app/tokens.dart';
import 'package:qingluan/features/chat/workbench_screen.dart';
import 'package:qingluan/features/settings/settings_screen.dart';

import 'workbench_test_support.dart';

void main() {
  for (final reduced in [false, true]) {
    testWidgets(reduced ? '减少动态效果时直接切换主页与设置' : '主页与设置往返仅淡入，不移动页面', (
      tester,
    ) async {
      final dispatcher = tester.binding.platformDispatcher;
      dispatcher.accessibilityFeaturesTestValue = FakeAccessibilityFeatures(
        disableAnimations: reduced,
      );
      addTearDown(dispatcher.clearAccessibilityFeaturesTestValue);
      await pumpWorkbench(tester, FakeRuntimeState());

      Future<void> switchPage(String label, Type target) async {
        await tester.tap(find.text(label));
        await tester.pump();
        await tester.pump(QingluanMotion.standard ~/ 2);
        final page = find.byType(target);
        expect(tester.getTopLeft(page), Offset.zero);
        final route = ModalRoute.of(tester.element(page))!;
        if (reduced) {
          expect(route.transitionDuration, Duration.zero);
        } else {
          final fade = find.ancestor(
            of: page,
            matching: find.byType(FadeTransition),
          );
          expect(
            tester.widget<FadeTransition>(fade).opacity.value,
            inExclusiveRange(0, 1),
          );
          expect(route.transitionDuration, QingluanMotion.standard);
        }
        await tester.pumpAndSettle();
        expect(page, findsOneWidget);
      }

      await switchPage('设置', SettingsScreen);
      await switchPage('返回应用', WorkbenchScreen);
    });
  }
}
