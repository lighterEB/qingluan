import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/alert_dialog.dart';
import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../app/v4_surface.dart';
import '../../core/runtime/runtime_providers.dart';
import '../../l10n/generated/app_localizations.dart';
import 'resource_models.dart';
import 'resources_provider.dart';
import 'skill_editor_dialog.dart';

/// 独立技能管理面板（v4：2 列卡片网格 + 右侧常驻 SKILL.md 详情与编辑抽屉）。
class SkillsPane extends ConsumerStatefulWidget {
  const SkillsPane({super.key});

  @override
  ConsumerState<SkillsPane> createState() => _SkillsPaneState();
}

class _SkillsPaneState extends ConsumerState<SkillsPane> {
  String? _selectedId;
  String? _loadedPath;
  String _loadedBody = '';
  bool _loadingBody = false;

  Future<void> _ensureBodyLoaded(ResourceItem? skill) async {
    if (skill == null || _loadedPath == skill.path) return;
    _loadedPath = skill.path;
    final api = ref.read(runtimeApiProvider);
    if (api == null) return;
    setState(() {
      _loadingBody = true;
      _loadedBody = '';
    });
    try {
      final resp = await api.getJson(
        '/api/skills/content?path=${Uri.encodeQueryComponent(skill.path)}',
      );
      final data = resp['skill'] as Map<String, dynamic>?;
      if (mounted && _loadedPath == skill.path) {
        setState(() => _loadedBody = data?['body'] as String? ?? '');
      }
    } catch (_) {
      // 保留空正文，避免未连通或只读文件报错打断页面。
    } finally {
      if (mounted && _loadedPath == skill.path) {
        setState(() => _loadingBody = false);
      }
    }
  }

  Future<void> _openEditor(BuildContext context, ResourceItem? skill) async {
    String initialBody = skill?.path == _loadedPath ? _loadedBody : '';
    if (skill != null && initialBody.isEmpty) {
      final api = ref.read(runtimeApiProvider);
      if (api != null) {
        try {
          final resp = await api.getJson(
            '/api/skills/content?path=${Uri.encodeQueryComponent(skill.path)}',
          );
          final data = resp['skill'] as Map<String, dynamic>?;
          initialBody = data?['body'] as String? ?? '';
        } catch (_) {}
      }
    }
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (_) => SkillEditorDialog(skill: skill, initialBody: initialBody),
    );
    if (mounted) {
      _loadedPath = null;
      setState(() {});
    }
  }

  Future<void> _confirmDeleteSkill(
    BuildContext context,
    ResourceItem skill,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => QingluanAlertDialog(
        title: Text(l10n.skillDeleteTitle(skill.name)),
        content: Text(l10n.skillDeleteDesc),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final api = ref.read(runtimeApiProvider);
    if (api == null) return;
    try {
      await api.delete('/api/skills/custom/${Uri.encodeComponent(skill.name)}');
      if (!mounted) return;
      _loadedPath = null;
      await ref.read(resourcesProvider.notifier).refresh();
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$error')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final state = ref.watch(resourcesProvider);
    final skills = state.catalog.skills;
    final selected =
        skills.where((s) => s.id == _selectedId).firstOrNull ??
        skills.firstOrNull;
    if (selected != null && _loadedPath != selected.path) {
      Future.microtask(() => _ensureBodyLoaded(selected));
    }

    return V4TwoColumnStage(
      drawer: selected == null
          ? null
          : _SkillDetailDrawer(
              skill: selected,
              body: _loadedPath == selected.path ? _loadedBody : '',
              loading: _loadingBody,
              onEdit: () => _openEditor(context, selected),
              onDelete: () => _confirmDeleteSkill(context, selected),
            ),
      main: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          V4PageHeader(
            title: l10n.settingsSkills,
            actions: [
              FilledButton.icon(
                onPressed: () => _openEditor(context, null),
                icon: const Icon(LucideIcons.plus, size: 15),
                label: Text(l10n.skillNew),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (skills.isEmpty)
            V4SurfaceCard(
              backgroundColor: surfaces.subtle,
              child: Text(
                l10n.skillEmpty,
                style: TextStyle(fontSize: 12.5, color: surfaces.inkMuted),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final cols = constraints.maxWidth >= 520 ? 2 : 1;
                const gap = 12.0;
                final width = (constraints.maxWidth - gap * (cols - 1)) / cols;
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    for (final skill in skills)
                      SizedBox(
                        width: width,
                        child: _SkillGridCard(
                          skill: skill,
                          selected: selected?.id == skill.id,
                          onSelect: () =>
                              setState(() => _selectedId = skill.id),
                          onToggle: (next) => ref
                              .read(resourcesProvider.notifier)
                              .toggle(item: skill, enabled: next),
                        ),
                      ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }
}

class _SkillGridCard extends StatelessWidget {
  const _SkillGridCard({
    required this.skill,
    required this.selected,
    required this.onSelect,
    required this.onToggle,
  });

  final ResourceItem skill;
  final bool selected;
  final VoidCallback onSelect;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    return V4SurfaceCard(
      selected: selected,
      onTap: onSelect,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              V4CardIconBox(icon: LucideIcons.sparkles, accent: skill.enabled),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      skill.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: surfaces.ink,
                      ),
                    ),
                    Text(
                      '/skill:${skill.name}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.2,
                        fontFamily: QingluanFonts.mono,
                        fontFamilyFallback: QingluanFonts.monoFallback,
                        color: surfaces.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              Switch(value: skill.enabled, onChanged: onToggle),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            skill.description.isEmpty ? '无简介' : skill.description,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.8,
              height: 1.4,
              color: surfaces.inkMuted,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            children: [
              V4Pill(
                text: skill.scope == 'workspace'
                    ? l10n.promptsScopeWorkspace
                    : l10n.promptsScopeUser,
              ),
              V4Pill(text: skill.origin, tone: V4PillTone.accent),
            ],
          ),
        ],
      ),
    );
  }
}

class _SkillDetailDrawer extends StatelessWidget {
  const _SkillDetailDrawer({
    required this.skill,
    required this.body,
    required this.loading,
    required this.onEdit,
    required this.onDelete,
  });

  final ResourceItem skill;
  final String body;
  final bool loading;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final scheme = Theme.of(context).colorScheme;
    final editable = skill.scope == 'user' && skill.origin != 'package';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    skill.name,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: surfaces.ink,
                    ),
                  ),
                  Text(
                    skill.path,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontFamily: QingluanFonts.mono,
                      fontFamilyFallback: QingluanFonts.monoFallback,
                      color: surfaces.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
            ActionChip(
              label: Text(
                '/skill:${skill.name}',
                style: TextStyle(
                  fontSize: 11,
                  fontFamily: QingluanFonts.mono,
                  fontFamilyFallback: QingluanFonts.monoFallback,
                ),
              ),
              visualDensity: VisualDensity.compact,
              onPressed: () {
                Clipboard.setData(ClipboardData(text: '/skill:${skill.name}'));
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('已复制 /skill:${skill.name}')),
                );
              },
            ),
          ],
        ),
        const SizedBox(height: 14),
        V4FieldGroup(
          label: 'SKILL.md 指令内容',
          child: Container(
            width: double.infinity,
            constraints: const BoxConstraints(minHeight: 160),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: surfaces.codeBg,
              borderRadius: BorderRadius.circular(QingluanRadius.sm),
              border: Border.all(color: surfaces.border),
            ),
            child: loading
                ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
                : SelectableText(
                    body.trim().isEmpty ? skill.description : body.trim(),
                    style: TextStyle(
                      fontSize: 11.8,
                      height: 1.55,
                      fontFamily: QingluanFonts.mono,
                      fontFamilyFallback: QingluanFonts.monoFallback,
                      color: surfaces.inkSecondary,
                    ),
                  ),
          ),
        ),
        if (editable) ...[
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: onEdit,
                icon: const Icon(LucideIcons.pencil, size: 14),
                label: Text(l10n.skillEdit),
              ),
              OutlinedButton.icon(
                onPressed: onDelete,
                icon: Icon(LucideIcons.trash2, size: 14, color: scheme.error),
                label: Text(l10n.delete, style: TextStyle(color: scheme.error)),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
