import 'package:material_ui/material_ui.dart';

import 'theme.dart';
import 'tokens.dart';

/// v4 外置标签表单项：避免浮动标签骑跨双色边框造成文字截断。
class V4FieldGroup extends StatelessWidget {
  const V4FieldGroup({
    super.key,
    required this.label,
    required this.child,
    this.hint,
  });

  final String label;
  final Widget child;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: surfaces.inkSecondary,
          ),
        ),
        const SizedBox(height: 5),
        child,
        if (hint != null && hint!.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            hint!,
            style: TextStyle(
              fontSize: 11.5,
              color: surfaces.inkMuted,
              height: 1.35,
            ),
          ),
        ],
      ],
    );
  }
}

enum V4PillTone { neutral, accent, success, warn, danger }

/// v4 紧凑信息胶囊标签。
class V4Pill extends StatelessWidget {
  const V4Pill({
    super.key,
    required this.text,
    this.tone = V4PillTone.neutral,
    this.mono = false,
  });

  final String text;
  final V4PillTone tone;
  final bool mono;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    final scheme = Theme.of(context).colorScheme;
    final (bg, fg, border) = switch (tone) {
      V4PillTone.neutral => (
        surfaces.subtle,
        surfaces.inkSecondary,
        surfaces.border,
      ),
      V4PillTone.accent => (
        scheme.primaryContainer,
        scheme.onPrimaryContainer,
        scheme.primary.withValues(alpha: 0.28),
      ),
      V4PillTone.success => (
        surfaces.successContainer,
        surfaces.onSuccessContainer,
        surfaces.success.withValues(alpha: 0.3),
      ),
      V4PillTone.warn => (
        scheme.tertiaryContainer,
        scheme.onTertiaryContainer,
        scheme.tertiary.withValues(alpha: 0.35),
      ),
      V4PillTone.danger => (
        scheme.errorContainer,
        scheme.onErrorContainer,
        scheme.error.withValues(alpha: 0.35),
      ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: border),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10.8,
          fontWeight: FontWeight.w500,
          color: fg,
          fontFamily: mono ? QingluanFonts.mono : null,
          fontFamilyFallback: mono ? QingluanFonts.monoFallback : null,
        ),
      ),
    );
  }
}

/// v4 图标方框（34×34，用于模型服务商、MCP 服务与技能卡片）。
class V4CardIconBox extends StatelessWidget {
  const V4CardIconBox({super.key, required this.icon, this.accent = false});

  final IconData icon;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: accent ? scheme.primaryContainer : surfaces.subtle,
        borderRadius: BorderRadius.circular(QingluanRadius.md),
        border: Border.all(
          color: accent
              ? scheme.primary.withValues(alpha: 0.25)
              : surfaces.border,
        ),
      ),
      alignment: Alignment.center,
      child: Icon(
        icon,
        size: 16,
        color: accent ? scheme.primary : surfaces.inkSecondary,
      ),
    );
  }
}

/// v4 小节标题。
class V4SectionTitle extends StatelessWidget {
  const V4SectionTitle({super.key, required this.text, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    return Row(
      children: [
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: surfaces.inkSecondary,
            ),
          ),
        ),
        ?trailing,
      ],
    );
  }
}
