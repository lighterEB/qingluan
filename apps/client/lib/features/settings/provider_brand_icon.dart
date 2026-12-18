import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import 'provider_brand.dart';

/// 模型服务商品牌图标。
///
/// 有品牌图形时渲染对应资产：彩色图形置于浅色底容器，单色图形跟随主题前景色；
/// 无品牌图形时显示名称首字，不臆造图形。
class ProviderBrandIcon extends StatelessWidget {
  const ProviderBrandIcon({
    super.key,
    required this.providerId,
    required this.name,
    this.baseUrl,
    this.size = 28,
  });

  final String providerId;
  final String name;
  final String? baseUrl;
  final double size;

  static const double _largeSize = 40;

  bool get isLarge => size >= _largeSize;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    final brand =
        providerBrandFor(providerId) ?? providerBrandForBaseUrl(baseUrl);
    final radius = size >= _largeSize
        ? QingluanRadius.md
        : QingluanRadius.sm;
    if (brand == null) {
      return _frame(
        radius: radius,
        color: surfaces.subtle,
        border: surfaces.border,
        child: Text(
          _initial(name, providerId),
          style: TextStyle(
            fontSize: isLarge ? 15 : 12,
            fontWeight: FontWeight.w600,
            color: surfaces.inkSecondary,
            fontFamily: QingluanFonts.sans,
          ),
        ),
      );
    }
    if (brand.colored) {
      return _frame(
        radius: radius,
        color: Colors.white,
        border: surfaces.borderSubtle,
        child: _svg(brand),
      );
    }
    return _frame(
      radius: radius,
      color: surfaces.subtle,
      border: surfaces.border,
      child: _svg(brand, color: surfaces.ink),
    );
  }

  Widget _frame({
    required double radius,
    required Color color,
    required Color border,
    required Widget child,
  }) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: border),
      ),
      child: child,
    );
  }

  Widget _svg(ProviderBrand brand, {Color? color}) {
    final glyph = isLarge ? 24.0 : 18.0;
    return SvgPicture.asset(
      brand.asset,
      width: glyph,
      height: glyph,
      colorFilter: color == null
          ? null
          : ColorFilter.mode(color, BlendMode.srcIn),
    );
  }

  static String _initial(String name, String providerId) {
    final trimmed = name.trim();
    if (trimmed.isNotEmpty) return trimmed.characters.first.toUpperCase();
    final id = providerId.trim();
    return id.isEmpty ? '?' : id.characters.first.toUpperCase();
  }
}
