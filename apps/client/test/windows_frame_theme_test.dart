import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/app/theme.dart';
import 'package:qingluan/app/windows_frame_theme.dart';

void main() {
  const channel = MethodChannel('qingluan/window');

  testWidgets('Windows frame follows effective light, dark and system theme', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final dispatcher = tester.binding.platformDispatcher;
    dispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(dispatcher.clearPlatformBrightnessTestValue);
    final calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      calls.add(call);
      return null;
    });
    addTearDown(() {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      );
    });

    final mode = ValueNotifier(ThemeMode.system);
    addTearDown(mode.dispose);
    await tester.pumpWidget(
      ValueListenableBuilder(
        valueListenable: mode,
        builder: (context, value, child) => MaterialApp(
          theme: buildQingluanTheme(Brightness.light),
          darkTheme: buildQingluanTheme(Brightness.dark),
          themeMode: value,
          builder: (context, child) => WindowsFrameTheme(child: child!),
          home: const SizedBox.shrink(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(calls.map((c) => c.arguments), [false]);

    mode.value = ThemeMode.dark;
    await tester.pumpAndSettle();
    expect(calls.map((c) => c.arguments), [false, true]);

    dispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(calls.map((c) => c.arguments), [false, true]);

    mode.value = ThemeMode.light;
    await tester.pumpAndSettle();
    expect(calls.map((c) => c.arguments), [false, true, false]);

    mode.value = ThemeMode.system;
    await tester.pumpAndSettle();
    expect(calls.map((c) => c.arguments), [false, true, false, true]);

    dispatcher.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();
    expect(calls.map((c) => c.arguments), [false, true, false, true, false]);
    expect(calls.every((c) => c.method == 'setFrameDarkMode'), isTrue);
  });

  testWidgets('non-Windows does not send frame theme messages', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    var calls = 0;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      calls++;
      return null;
    });
    addTearDown(() {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      );
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: buildQingluanTheme(Brightness.dark),
        builder: (context, child) => WindowsFrameTheme(child: child!),
        home: const SizedBox.shrink(),
      ),
    );
    await tester.pumpAndSettle();
    expect(calls, 0);
  });
}
