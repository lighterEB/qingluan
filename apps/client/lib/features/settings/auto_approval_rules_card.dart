import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/tokens.dart';
import '../../app/v4_surface.dart';
import '../../l10n/generated/app_localizations.dart';
import 'auto_approval_provider.dart';

/// 主代理自动审批白名单与不可绕过红线（v4 卡片与扁平列表风格）。
class AutoApprovalRulesCard extends ConsumerStatefulWidget {
  const AutoApprovalRulesCard({super.key});

  @override
  ConsumerState<AutoApprovalRulesCard> createState() =>
      _AutoApprovalRulesCardState();
}

class _AutoApprovalRulesCardState extends ConsumerState<AutoApprovalRulesCard> {
  final _controller = TextEditingController();
  String? _error;
  bool _submitting = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final value = _controller.text.trim();
    if (value.isEmpty) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await ref.read(autoApprovalProvider.notifier).addRule(value);
      _controller.clear();
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final state = ref.watch(autoApprovalProvider);
    final notifier = ref.read(autoApprovalProvider.notifier);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        V4SectionTitle(text: l10n.autoApprovalRulesTitle),
        const SizedBox(height: 10),
        V4SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final rule in state.rules)
                    InputChip(
                      selected: rule.enabled,
                      label: Text(
                        rule.pattern,
                        style: TextStyle(
                          fontSize: 12,
                          fontFamily: QingluanFonts.mono,
                          fontFamilyFallback: QingluanFonts.monoFallback,
                        ),
                      ),
                      onSelected: (next) => notifier.toggleRule(rule.id, next),
                      onDeleted: rule.builtin
                          ? null
                          : () => notifier.deleteRule(rule.id),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      enabled: !_submitting,
                      onSubmitted: (_) => _add(),
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: l10n.autoApprovalRuleInputHint,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: _submitting ? null : _add,
                    icon: const Icon(LucideIcons.plus, size: 15),
                    label: Text(l10n.autoApprovalRuleAdd),
                  ),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  style: TextStyle(fontSize: 12, color: scheme.error),
                ),
              ],
            ],
          ),
        ),
        if (state.redlines.isNotEmpty) ...[
          const SizedBox(height: 18),
          V4SectionTitle(text: l10n.autoApprovalRedlinesTitle),
          const SizedBox(height: 10),
          V4FlatList(
            children: [
              for (final item in state.redlines)
                V4FlatRow(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 9,
                  ),
                  title: Row(
                    children: [
                      Icon(
                        LucideIcons.shieldAlert,
                        size: 14,
                        color: scheme.error,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          item.label,
                          style: const TextStyle(fontSize: 12.5),
                        ),
                      ),
                    ],
                  ),
                  trailing: const V4Pill(text: '始终拦截', tone: V4PillTone.warn),
                ),
            ],
          ),
        ],
      ],
    );
  }
}
