import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/alert_dialog.dart';
import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../app/v4_surface.dart';
import '../../core/runtime/runtime_models.dart';
import '../../core/runtime/runtime_providers.dart';
import '../../l10n/generated/app_localizations.dart';
import '../session/session_provider.dart';
import 'resource_models.dart';
import 'resources_provider.dart';
import 'skill_detail_drawer.dart';
import 'skill_editor_dialog.dart';

/// 独立技能管理面板（v4：2 列卡片网格 + 右侧常驻 SKILL.md 详情与编辑抽屉）。
class SkillsPane extends ConsumerStatefulWidget {
  const SkillsPane({super.key});

  @override
  ConsumerState<SkillsPane> createState() => _SkillsPaneState();
}

class _SkillsPaneState extends ConsumerState<SkillsPane> {
  String? _selectedId;
  String? _loadedKey;
  String _loadedBody = '';
  bool _loadedEditable = false;
  bool _loadingBody = false;
  String? _loadError;
  int _loadGeneration = 0;

  String _contentPath(ResourceItem skill, String? workspaceId) {
    final query = <String, String>{
      'path': skill.path,
      if (workspaceId != null && workspaceId.isNotEmpty)
        'workspaceId': workspaceId,
    };
    return Uri(path: '/api/skills/content', queryParameters: query).toString();
  }

  String _skillKey(ResourceItem skill, String? workspaceId) =>
      '${workspaceId ?? ''}|${skill.path}';

  Future<void> _ensureBodyLoaded(
    ResourceItem? skill,
    String? workspaceId, {
    bool force = false,
  }) async {
    if (skill == null) return;
    final key = _skillKey(skill, workspaceId);
    if (!force && _loadedKey == key) return;
    final api = ref.read(runtimeApiProvider);
    if (api == null) return;
    final generation = ++_loadGeneration;
    _loadedKey = key;
    setState(() {
      _loadingBody = true;
      _loadedBody = '';
      _loadedEditable = false;
      _loadError = null;
    });
    try {
      final resp = await api.getJson(_contentPath(skill, workspaceId));
      final data = resp['skill'] as Map<String, dynamic>?;
      if (!mounted ||
          _loadGeneration != generation ||
          _loadedKey != key ||
          ref.read(runtimeApiProvider) != api) {
        return;
      }
      setState(() {
        _loadedBody = data?['body'] as String? ?? '';
        _loadedEditable = data?['editable'] as bool? ?? false;
        _loadError = null;
      });
    } catch (error) {
      if (!mounted || _loadGeneration != generation || _loadedKey != key) {
        return;
      }
      final message = error is RuntimeApiException
          ? error.message
          : '加载技能正文失败：$error';
      setState(() {
        _loadedBody = '';
        _loadedEditable = false;
        _loadError = message;
      });
    } finally {
      if (mounted && _loadGeneration == generation && _loadedKey == key) {
        setState(() => _loadingBody = false);
      }
    }
  }

  Future<void> _openEditor(
    BuildContext context,
    ResourceItem? skill,
    String? workspaceId,
  ) async {
    String initialBody = '';
    if (skill != null) {
      final key = _skillKey(skill, workspaceId);
      if (_loadedKey == key && !_loadingBody && _loadError == null) {
        if (!_loadedEditable) return;
        initialBody = _loadedBody;
      } else {
        final api = ref.read(runtimeApiProvider);
        if (api == null) return;
        try {
          final resp = await api.getJson(_contentPath(skill, workspaceId));
          final data = resp['skill'] as Map<String, dynamic>?;
          if (data?['editable'] != true) return;
          initialBody = data?['body'] as String? ?? '';
        } catch (error) {
          if (context.mounted) {
            final msg = error is RuntimeApiException
                ? error.message
                : '无法读取技能原文，已取消编辑以防覆盖：$error';
            ScaffoldMessenger.of(context)
                .showSnackBar(SnackBar(content: Text(msg)));
          }
          return;
        }
      }
    }
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (_) => SkillEditorDialog(skill: skill, initialBody: initialBody),
    );
    if (mounted) {
      _loadedKey = null;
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
      _loadedKey = null;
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
    final workspaceId = ref.watch(
      sessionsProvider.select((sessions) => sessions.activeWorkspaceId),
    );
    final skills = state.catalog.skills;
    final selected =
        skills.where((s) => s.id == _selectedId).firstOrNull ??
        skills.firstOrNull;
    final expectedKey = selected == null
        ? null
        : _skillKey(selected, workspaceId);
    if (selected != null && _loadedKey != expectedKey) {
      Future.microtask(() => _ensureBodyLoaded(selected, workspaceId));
    }

    final isCurrentLoaded = expectedKey != null && _loadedKey == expectedKey;
    return V4TwoColumnStage(
      drawer: selected == null
          ? null
          : SkillDetailDrawer(
              skill: selected,
              body: isCurrentLoaded ? _loadedBody : '',
              loading: _loadingBody || !isCurrentLoaded,
              errorMessage: isCurrentLoaded ? _loadError : null,
              editable:
                  isCurrentLoaded &&
                  !_loadingBody &&
                  _loadError == null &&
                  _loadedEditable,
              onRetry: () =>
                  _ensureBodyLoaded(selected, workspaceId, force: true),
              onEdit: () => _openEditor(context, selected, workspaceId),
              onDelete: () => _confirmDeleteSkill(context, selected),
            ),
      main: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          V4PageHeader(
            title: l10n.settingsSkills,
            actions: [
              FilledButton.icon(
                onPressed: () => _openEditor(context, null, workspaceId),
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
