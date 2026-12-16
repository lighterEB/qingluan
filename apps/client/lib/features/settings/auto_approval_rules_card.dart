import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../l10n/generated/app_localizations.dart';
import 'auto_approval_provider.dart';

/// 主代理自动审批白名单与不可绕过红线卡片。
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
    final surfaces = context.surfaces;
    final scheme = Theme.of(context).colorScheme;
    final state = ref.watch(autoApprovalProvider);
    final notifier = ref.read(autoApprovalProvider.notifier);

    return Material(
      color: surfaces.subtle,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(QingluanRadius.xl),
        side: BorderSide(color: surfaces.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.autoApprovalRulesTitle,
              style: Theme.of(context).textTheme.titleSmall,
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
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 9,
                      ),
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
            const SizedBox(height: 12),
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
            if (state.redlines.isNotEmpty) ...[
              const SizedBox(height: 14),
              Divider(height: 1, color: surfaces.border),
              const SizedBox(height: 12),
              Text(
                l10n.autoApprovalRedlinesTitle,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: scheme.error,
                ),
              ),
              const SizedBox(height: 6),
              for (final item in state.redlines)
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Row(
                    children: [
                      Icon(
                        LucideIcons.shieldAlert,
                        size: 13,
                        color: scheme.error,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          item.label,
                          style: TextStyle(
                            fontSize: 12,
                            color: surfaces.inkSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
