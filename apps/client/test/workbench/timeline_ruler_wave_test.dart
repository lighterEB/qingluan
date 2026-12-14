import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/app/theme.dart';
import 'package:qingluan/features/chat/timeline_ruler.dart';
import 'package:qingluan/l10n/generated/app_localizations.dart';

List<TimelineTurnAnchor> _anchors(int count) => [
  for (var i = 0; i < count; i++)
    TimelineTurnAnchor(
      row: i * 2,
      id: 'u$i',
      preview: '第 ${i + 1} 轮问题：核查波浪游标交互细节',
      failed: i == 3,
      matched: i == 11,
      pending: false,
    ),
];

Widget _host(
  List<TimelineTurnAnchor> anchors, {
  bool disableAnimations = false,
}) {
  return MaterialApp(
    theme: buildQingluanTheme(Brightness.light),
    localizationsDelegates: [
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('zh', 'CN'),
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: disableAnimations),
      child: Scaffold(
        body: Center(
          child: SizedBox(
            width: 360,
            height: 600,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  right: 6,
                  top: 0,
                  bottom: 0,
                  width: 32,
                  child: TimelineRuler(
                    anchors: anchors,
                    active: 14,
                    onNavigate: (_) {},
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  test('timelineRulerWaveFactor 峰值、对称性、单调衰减与边界归零', () {
    expect(timelineRulerWaveFactor(0, 42), closeTo(1.0, 1e-6));
    expect(
      timelineRulerWaveFactor(12, 42),
      closeTo(timelineRulerWaveFactor(-12, 42), 1e-6),
    );
    expect(
      timelineRulerWaveFactor(10, 42),
      greaterThan(timelineRulerWaveFactor(20, 42)),
    );
    expect(
      timelineRulerWaveFactor(20, 42),
      greaterThan(timelineRulerWaveFactor(30, 42)),
    );
    expect(timelineRulerWaveFactor(42, 42), 0);
    expect(timelineRulerWaveFactor(60, 42), 0);
    expect(timelineRulerWaveFactor(0, 0), 0);
  });

  testWidgets('导航尺垂直居中，悬停淡入箭头、呈现右齐平波浪与左侧预览浮标', (tester) async {
    await tester.pumpWidget(_host(_anchors(15)));
    await tester.pumpAndSettle();

    final containerRect = tester.getRect(find.byType(Stack).first);
    final rulerRect = tester.getRect(find.byKey(const Key('timeline_ruler')));
    expect(rulerRect.center.dy, closeTo(containerRect.center.dy, 1.5));

    double arrowOpacity(String tooltip) => tester
        .widget<AnimatedOpacity>(
          find
              .ancestor(
                of: find.byTooltip(tooltip),
                matching: find.byType(AnimatedOpacity),
              )
              .first,
        )
        .opacity;

    double barWidth(String id) =>
        tester.getSize(find.byKey(ValueKey('timeline_bar-$id'))).width;
    double barRight(String id) =>
        tester.getRect(find.byKey(ValueKey('timeline_bar-$id'))).right;

    // 静默态：箭头隐藏，无浮标，非当前项等宽且短于当前项
    expect(arrowOpacity('上一轮提问'), 0);
    expect(arrowOpacity('下一轮提问'), 0);
    expect(find.byKey(const Key('timeline_ruler_callout')), findsNothing);
    expect(barWidth('u7'), closeTo(barWidth('u0'), 0.2));
    expect(barWidth('u14'), greaterThan(barWidth('u7')));

    // 悬停到 u7：箭头淡入，波峰逐级递减，右边缘齐平，左侧浮标紧随其左
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(
      location: tester.getCenter(
        find.byKey(const ValueKey('timeline_anchor-u7')),
      ),
    );
    await tester.pumpAndSettle();

    expect(arrowOpacity('上一轮提问'), 1);
    expect(arrowOpacity('下一轮提问'), 1);
    expect(barWidth('u7'), greaterThan(barWidth('u6')));
    expect(barWidth('u6'), greaterThan(barWidth('u5')));
    expect(barWidth('u5'), greaterThan(barWidth('u0')));
    expect(barRight('u7'), closeTo(barRight('u0'), 0.2));

    final callout = find.byKey(const Key('timeline_ruler_callout'));
    expect(callout, findsOneWidget);
    expect(
      find.descendant(of: callout, matching: find.text('第 8 轮')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: callout, matching: find.text('第 8 轮问题：核查波浪游标交互细节')),
      findsOneWidget,
    );
    expect(tester.getRect(callout).right, lessThan(rulerRect.left));

    // 移走鼠标后恢复静默
    await mouse.moveTo(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(arrowOpacity('上一轮提问'), 0);
    expect(find.byKey(const Key('timeline_ruler_callout')), findsNothing);
    expect(barWidth('u7'), closeTo(barWidth('u0'), 0.2));
  });

  testWidgets('减少动效时悬停仅高亮聚焦刻度，不扩散邻近波浪', (tester) async {
    await tester.pumpWidget(_host(_anchors(15), disableAnimations: true));
    await tester.pump();
    double barWidth(String id) =>
        tester.getSize(find.byKey(ValueKey('timeline_bar-$id'))).width;

    final rest = barWidth('u0');
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(
      location: tester.getCenter(
        find.byKey(const ValueKey('timeline_anchor-u7')),
      ),
    );
    await tester.pump();
    expect(barWidth('u7'), greaterThan(rest));
    expect(barWidth('u6'), closeTo(rest, 0.2));
  });
}
