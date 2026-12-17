import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

/// 内置助手轻量扁平本地 SVG 头像元数据与渲染组件。
class AssistantAvatarSpec {
  const AssistantAvatarSpec({
    required this.key,
    required this.label,
    required this.asset,
    required this.lightBg,
    required this.darkBg,
  });

  final String key;
  final String label;
  final String asset;
  final Color lightBg;
  final Color darkBg;
}

const List<AssistantAvatarSpec> assistantAvatarSpecs = [
  AssistantAvatarSpec(
    key: 'general',
    label: '通用',
    asset: 'assets/avatars/avatar-general.svg',
    lightBg: Color(0xFFE3F2F3),
    darkBg: Color(0xFF193539),
  ),
  AssistantAvatarSpec(
    key: 'reviewer',
    label: '评审',
    asset: 'assets/avatars/avatar-reviewer.svg',
    lightBg: Color(0xFFE6F4EC),
    darkBg: Color(0xFF193427),
  ),
  AssistantAvatarSpec(
    key: 'architect',
    label: '架构',
    asset: 'assets/avatars/avatar-architect.svg',
    lightBg: Color(0xFFE8ECFA),
    darkBg: Color(0xFF1E2540),
  ),
  AssistantAvatarSpec(
    key: 'debugger',
    label: '排障',
    asset: 'assets/avatars/avatar-debugger.svg',
    lightBg: Color(0xFFFBF0E1),
    darkBg: Color(0xFF3A2A18),
  ),
  AssistantAvatarSpec(
    key: 'designer',
    label: '设计',
    asset: 'assets/avatars/avatar-designer.svg',
    lightBg: Color(0xFFFCEAEF),
    darkBg: Color(0xFF3B1E28),
  ),
  AssistantAvatarSpec(
    key: 'research',
    label: '研究',
    asset: 'assets/avatars/avatar-research.svg',
    lightBg: Color(0xFFEEF0F4),
    darkBg: Color(0xFF252830),
  ),
  AssistantAvatarSpec(
    key: 'analyst',
    label: '数据',
    asset: 'assets/avatars/avatar-analyst.svg',
    lightBg: Color(0xFFE5F4F1),
    darkBg: Color(0xFF183430),
  ),
  AssistantAvatarSpec(
    key: 'devops',
    label: '构建',
    asset: 'assets/avatars/avatar-devops.svg',
    lightBg: Color(0xFFF1EBFA),
    darkBg: Color(0xFF2B203D),
  ),
];

/// 将历史图标标识或角色图标键规范化为 8 枚内置头像之一。
AssistantAvatarSpec resolveAssistantAvatar(String? rawKey) {
  final key = switch (rawKey?.trim()) {
    'general' || 'bot' || 'sparkles' || null || '' => 'general',
    'reviewer' || 'shield' || 'shield-check' => 'reviewer',
    'architect' || 'compass' || 'layers' => 'architect',
    'debugger' || 'bug' || 'wrench' => 'debugger',
    'designer' || 'palette' => 'designer',
    'research' || 'book-open' || 'file-text' => 'research',
    'analyst' || 'brain' => 'analyst',
    'devops' || 'terminal' || 'code' => 'devops',
    final other => other,
  };
  for (final spec in assistantAvatarSpecs) {
    if (spec.key == key) return spec;
  }
  return assistantAvatarSpecs.first;
}

/// 圆形助手插画头像。
class AssistantAvatarCircle extends StatelessWidget {
  const AssistantAvatarCircle({
    super.key,
    required this.iconKey,
    this.size = 24,
  });

  final String? iconKey;
  final double size;

  @override
  Widget build(BuildContext context) {
    final spec = resolveAssistantAvatar(iconKey);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ClipOval(
      child: Container(
        width: size,
        height: size,
        color: isDark ? spec.darkBg : spec.lightBg,
        child: SvgPicture.asset(
          spec.asset,
          width: size,
          height: size,
          fit: BoxFit.cover,
        ),
      ),
    );
  }
}

/// 助手卡片顶部的柔和背景插画横幅。
class AssistantAvatarBanner extends StatelessWidget {
  const AssistantAvatarBanner({
    super.key,
    required this.iconKey,
    this.height = 68,
    this.badge,
    this.alignLeft = false,
  });

  final String? iconKey;
  final double height;
  final Widget? badge;
  final bool alignLeft;

  @override
  Widget build(BuildContext context) {
    final spec = resolveAssistantAvatar(iconKey);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      height: height,
      color: isDark ? spec.darkBg : spec.lightBg,
      child: Stack(
        alignment: alignLeft ? Alignment.bottomLeft : Alignment.bottomCenter,
        children: [
          Padding(
            padding: alignLeft
                ? const EdgeInsets.only(left: 14)
                : EdgeInsets.zero,
            child: SvgPicture.asset(
              spec.asset,
              width: height - 8,
              height: height - 8,
              fit: BoxFit.contain,
            ),
          ),
          if (badge case final tag?) Positioned(top: 8, right: 8, child: tag),
        ],
      ),
    );
  }
}
