import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../app/v4_surface.dart';
import '../../core/runtime/runtime_providers.dart';
import '../../l10n/generated/app_localizations.dart';
import 'prompt_preview_drawer.dart';
import 'prompt_template_dialog.dart';
import 'prompt_templates_grid.dart';
import 'prompts_provider.dart';

/// 提示词与规则设置面板（v4：顶部四层继承链 + 下划线标签 + 右侧常驻实时合成预览抽屉）。
class PromptsPane extends ConsumerStatefulWidget {
  const PromptsPane({super.key, this.onUnsavedChanges});

  final ValueChanged<bool>? onUnsavedChanges;

  @override
  ConsumerState<PromptsPane> createState() => _PromptsPaneState();
}

class _PromptsPaneState extends ConsumerState<PromptsPane> {
  final _appendCtrl = TextEditingController();
  final _personalCtrl = TextEditingController();
  final _overrideCtrl = TextEditingController();
  int _tab = 0;
  bool _replaceMode = false;
  bool _hydrated = false;
  bool _hydrating = false;
  bool _saving = false;
  bool _lastUnsaved = false;
  String _initialAppend = '';
  String _initialPersonal = '';
  String _initialOverride = '';
  final Set<TextEditingController> _edited = {};
  String? _previewWorkspaceId;
  String? _previewAssistantId;

  bool get _hasUnsavedChanges =>
      _hydrated &&
      (_appendCtrl.text != _initialAppend ||
          _personalCtrl.text != _initialPersonal ||
          _overrideCtrl.text != _initialOverride);

  void _notifyUnsavedChanged() {
    final dirty = _hasUnsavedChanges;
    if (dirty == _lastUnsaved) return;
    _lastUnsaved = dirty;
    widget.onUnsavedChanges?.call(dirty);
  }

  @override
  void initState() {
    super.initState();
    for (final controller in [_appendCtrl, _personalCtrl, _overrideCtrl]) {
      controller.addListener(() {
        if (!_hydrating) {
          _edited.add(controller);
          _notifyUnsavedChanged();
          if (mounted) setState(() {});
        }
      });
    }
  }

  @override
  void dispose() {
    _appendCtrl.dispose();
    _personalCtrl.dispose();
    _overrideCtrl.dispose();
    super.dispose();
  }

  void _syncIfNeeded(PromptsState state) {
    if (_hydrated || !state.isLoaded) return;
    _hydrated = true;
    final global = state.global;
    _initialAppend = global.appendSystem;
    _initialPersonal = global.personalRules;
    _initialOverride = global.systemOverride;
    _hydrating = true;
    if (!_edited.contains(_appendCtrl)) _appendCtrl.text = _initialAppend;
    if (!_edited.contains(_personalCtrl)) {
      _personalCtrl.text = _initialPersonal;
    }
    if (!_edited.contains(_overrideCtrl)) {
      _overrideCtrl.text = _initialOverride;
      _replaceMode =
          _initialOverride.trim().isNotEmpty && _initialAppend.trim().isEmpty;
    }
    _hydrating = false;
  }

  void _insertQuickRule(String line) {
    final target = _replaceMode ? _overrideCtrl : _appendCtrl;
    final current = target.text.trimRight();
    target.text = current.isEmpty ? line : '$current\n$line';
  }

  Future<void> _saveGlobal() async {
    final append = _appendCtrl.text != _initialAppend ? _appendCtrl.text : null;
    final personal = _personalCtrl.text != _initialPersonal
        ? _personalCtrl.text
        : null;
    final override = _overrideCtrl.text != _initialOverride
        ? _overrideCtrl.text
        : null;
    setState(() => _saving = true);
    try {
      await ref
          .read(promptsProvider.notifier)
          .saveGlobal(
            appendSystem: append,
            personalRules: personal,
            systemOverride: override,
          );
      if (mounted) {
        setState(() {
          _initialAppend = _appendCtrl.text;
          _initialPersonal = _personalCtrl.text;
          _initialOverride = _overrideCtrl.text;
        });
        _notifyUnsavedChanged();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context)!.promptsSavedNotice),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$error')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final state = ref.watch(promptsProvider);
    final connected = ref.watch(runtimeApiProvider) != null;
    _syncIfNeeded(state);

    return V4TwoColumnStage(
      drawer: PromptPreviewDrawer(
        preview: state.preview,
        workspaceId: _previewWorkspaceId,
        assistantId: _previewAssistantId,
        onChanged: (wsId, aId) {
          setState(() {
            _previewWorkspaceId = wsId;
            _previewAssistantId = aId;
          });
          ref
              .read(promptsProvider.notifier)
              .setPreviewContext(workspaceId: wsId, assistantId: aId);
        },
      ),
      main: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          V4PageHeader(
            title: l10n.settingsPrompts,
            actions: [
              if (_tab == 1)
                FilledButton.icon(
                  onPressed: connected
                      ? () => showDialog<void>(
                          context: context,
                          builder: (_) => const PromptTemplateDialog(),
                        )
                      : null,
                  icon: const Icon(LucideIcons.plus, size: 15),
                  label: Text(l10n.promptsTemplateNew),
                )
              else
                FilledButton(
                  onPressed: connected && state.isLoaded && !_saving
                      ? _saveGlobal
                      : null,
                  child: Text(l10n.promptsSaveRules),
                ),
            ],
          ),
          if (state.loadStatus == PromptsLoadStatus.failed) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.resourceLoadError,
                    style: TextStyle(
                      fontSize: 12,
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => ref.read(promptsProvider.notifier).refresh(),
                  child: Text(l10n.startupRetry),
                ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          _PromptLayerChain(activeIndex: _tab == 0 ? 0 : -1),
          const SizedBox(height: 12),
          V4TabsLine(
            tabs: [l10n.promptsTabRules, l10n.promptsTabTemplates],
            selectedIndex: _tab,
            onSelected: (i) => setState(() => _tab = i),
          ),
          const SizedBox(height: 16),
          if (_tab == 0)
            _GlobalRulesEditor(
              replaceMode: _replaceMode,
              appendCtrl: _appendCtrl,
              overrideCtrl: _overrideCtrl,
              personalCtrl: _personalCtrl,
              onModeChanged: (replace) =>
                  setState(() => _replaceMode = replace),
              onInsertQuickRule: _insertQuickRule,
            )
          else
            PromptTemplatesGrid(templates: state.templates),
        ],
      ),
    );
  }
}

class _PromptLayerChain extends StatelessWidget {
  const _PromptLayerChain({required this.activeIndex});

  final int activeIndex;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    final scheme = Theme.of(context).colorScheme;
    const labels = [
      '全局基础指令 (APPEND_SYSTEM.md)',
      '个人偏好 (AGENTS.md)',
      '工作区规范',
      '当前助手指令',
    ];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: surfaces.subtle,
        borderRadius: BorderRadius.circular(QingluanRadius.xl),
        border: Border.all(color: surfaces.border),
      ),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (var i = 0; i < labels.length; i++) ...[
            if (i > 0)
              Icon(LucideIcons.arrowRight, size: 13, color: surfaces.inkMuted),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: i == activeIndex
                    ? scheme.primaryContainer
                    : surfaces.sheet,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: i == activeIndex
                      ? scheme.primary.withValues(alpha: 0.32)
                      : surfaces.border,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 16,
                    height: 16,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i == activeIndex
                          ? scheme.primary
                          : surfaces.subtle,
                    ),
                    child: Text(
                      '${i + 1}',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: i == activeIndex
                            ? scheme.onPrimary
                            : surfaces.ink,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    labels[i],
                    style: TextStyle(
                      fontSize: 11.8,
                      fontWeight: i == activeIndex
                          ? FontWeight.w600
                          : FontWeight.w500,
                      color: i == activeIndex
                          ? scheme.onPrimaryContainer
                          : surfaces.inkSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _GlobalRulesEditor extends StatelessWidget {
  const _GlobalRulesEditor({
    required this.replaceMode,
    required this.appendCtrl,
    required this.overrideCtrl,
    required this.personalCtrl,
    required this.onModeChanged,
    required this.onInsertQuickRule,
  });

  final bool replaceMode;
  final TextEditingController appendCtrl;
  final TextEditingController overrideCtrl;
  final TextEditingController personalCtrl;
  final ValueChanged<bool> onModeChanged;
  final ValueChanged<String> onInsertQuickRule;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final scheme = Theme.of(context).colorScheme;
    final monoStyle = TextStyle(
      fontSize: 12.5,
      height: 1.55,
      fontFamily: QingluanFonts.mono,
      fontFamilyFallback: QingluanFonts.monoFallback,
      color: surfaces.ink,
    );
    const quickRules = [
      ('+ 简体中文输出', '- 回答默认使用简体中文，代码与命令保留原文'),
      ('+ 先给结论', '- 先给结论再给细节，不重复复述问题'),
      ('+ 最小改动', '- 优先最小有效改动，不夹带无关重构'),
    ];

    final hasAppend = appendCtrl.text.trim().isNotEmpty;
    final hasOverride = overrideCtrl.text.trim().isNotEmpty;
    final otherFileActive = replaceMode ? hasAppend : hasOverride;
    final otherFileName = replaceMode ? 'APPEND_SYSTEM.md' : 'SYSTEM.md';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: SegmentedButton<bool>(
            segments: [
              ButtonSegment(
                value: false,
                label: Text(
                  hasAppend
                      ? '追加指令 (APPEND_SYSTEM · 已配置)'
                      : '追加指令 (APPEND_SYSTEM)',
                ),
              ),
              ButtonSegment(
                value: true,
                label: Text(
                  hasOverride ? '替换指令 (SYSTEM · 已配置)' : '替换指令 (SYSTEM)',
                ),
              ),
            ],
            selected: {replaceMode},
            onSelectionChanged: (v) => onModeChanged(v.first),
          ),
        ),
        if (otherFileActive) ...[
          const SizedBox(height: 10),
          Container(
            key: const Key('prompts_coexisting_notice'),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: surfaces.subtle,
              borderRadius: BorderRadius.circular(QingluanRadius.md),
              border: Border.all(color: surfaces.border),
            ),
            child: Text(
              '另一份全局文件（$otherFileName）当前也有内容，保存后两者会同时生效；如需停用请切到对应标签清空后保存。',
              style: TextStyle(fontSize: 12, color: surfaces.inkSecondary),
            ),
          ),
        ],
        const SizedBox(height: 12),
        if (replaceMode) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: scheme.tertiaryContainer,
              borderRadius: BorderRadius.circular(QingluanRadius.md),
              border: Border.all(color: scheme.tertiary.withValues(alpha: 0.4)),
            ),
            child: Text(
              l10n.promptsSystemOverrideHint,
              style: TextStyle(fontSize: 12, color: scheme.onTertiaryContainer),
            ),
          ),
          V4FieldGroup(
            label: l10n.promptsSystemOverrideLabel,
            child: TextField(
              controller: overrideCtrl,
              minLines: 6,
              maxLines: 10,
              style: monoStyle,
              decoration: InputDecoration(
                filled: true,
                fillColor: surfaces.codeBg,
                hintText: l10n.promptsSystemOverrideHint,
              ),
            ),
          ),
        ] else
          V4FieldGroup(
            label: l10n.promptsAppendSystemLabel,
            child: TextField(
              controller: appendCtrl,
              minLines: 6,
              maxLines: 10,
              style: monoStyle,
              decoration: InputDecoration(
                filled: true,
                fillColor: surfaces.codeBg,
                hintText: l10n.promptsAppendSystemHint,
              ),
            ),
          ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final item in quickRules)
              ActionChip(
                label: Text(item.$1, style: const TextStyle(fontSize: 11.5)),
                visualDensity: VisualDensity.compact,
                onPressed: () => onInsertQuickRule(item.$2),
              ),
          ],
        ),
        const SizedBox(height: 18),
        V4FieldGroup(
          label: l10n.promptsPersonalRulesLabel,
          child: TextField(
            controller: personalCtrl,
            minLines: 5,
            maxLines: 9,
            style: monoStyle,
            decoration: InputDecoration(
              filled: true,
              fillColor: surfaces.codeBg,
              hintText: l10n.promptsPersonalRulesHint,
            ),
          ),
        ),
      ],
    );
  }
}
