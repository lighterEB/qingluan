import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Keeps the native Windows frame in sync with the effective Material theme.
/// The application theme remains the single source of truth.
class WindowsFrameTheme extends StatefulWidget {
  const WindowsFrameTheme({super.key, required this.child});

  final Widget child;

  @override
  State<WindowsFrameTheme> createState() => _WindowsFrameThemeState();
}

class _WindowsFrameThemeState extends State<WindowsFrameTheme> {
  static const _channel = MethodChannel('qingluan/window');
  Brightness? _brightness;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (defaultTargetPlatform != TargetPlatform.windows) return;
    final brightness = Theme.of(context).brightness;
    if (_brightness == brightness) return;
    _brightness = brightness;
    unawaited(_applyBrightness(brightness));
  }

  Future<void> _applyBrightness(Brightness brightness) async {
    try {
      await _channel.invokeMethod<void>(
        'setFrameDarkMode',
        brightness == Brightness.dark,
      );
    } on PlatformException catch (error) {
      // Older Windows versions may not support the DWM attribute.
      debugPrint('Windows frame theme: ${error.message}');
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
