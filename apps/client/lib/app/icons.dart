import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// I4 自定义图标的语义入口。通用图标使用 Lucide。
abstract final class QingluanIcons {
  static const String _assetBase = 'assets/icons';

  // 核心自定义图标资产
  static const String newSession = '$_assetBase/icon-new-session.svg';
  static const String pending = '$_assetBase/icon-pending.svg';
  static const String workspace = '$_assetBase/icon-workspace.svg';
  static const String assistant = '$_assetBase/icon-assistant.svg';
  static const String extension = '$_assetBase/icon-extension.svg';
  static const String toolApproval = '$_assetBase/icon-tool-approval.svg';
  static const String send = '$_assetBase/icon-send.svg';
}

/// 核心自定义图标的渲染组件，按当前图标主题着色。
class QingluanIcon extends StatelessWidget {
  const QingluanIcon(
    this.asset, {
    super.key,
    this.size = 20,
    this.color,
    this.semanticsLabel,
  });

  final String asset;
  final double size;
  final Color? color;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    return SvgPicture.asset(
      asset,
      width: size,
      height: size,
      colorFilter: color == null
          ? null
          : ColorFilter.mode(color!, BlendMode.srcIn),
      semanticsLabel: semanticsLabel,
    );
  }
}
