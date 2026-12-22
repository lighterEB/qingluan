import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/runtime/runtime_providers.dart';
import '../../l10n/generated/app_localizations.dart';
import '../chat/desktop_commands.dart';
import 'advanced_settings_card.dart';
import 'appearance_pane.dart';
import 'assistants_pane.dart';
import 'data_management_pane.dart';
import 'diagnostics_pane.dart';
import 'mcp_pane.dart';
import 'model_catalog_pane.dart';
import 'permissions_pane.dart';
import 'preferences_pane.dart';
import 'prompts_pane.dart';
import 'provider_confirm_dialogs.dart';
import 'providers_pane.dart';
import 'resources_pane.dart';
import 'settings_content.dart';
import 'settings_models.dart';
import 'settings_nav.dart';
import 'shortcuts_pane.dart';
import 'skills_pane.dart';
import 'updates_pane.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({
    super.key,
    this.initialSection = 'preferences',
    this.initialModel,
  });
  final String initialSection;
  final String? initialModel;
  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  late String _selectedId = widget.initialSection;
  late String? _modelKey = widget.initialModel;
  // 仅跨页入口保留来处。侧栏和命令面板选择分类时清空，不累积往返历史。
  ProviderLocation? _provider;
  ModelCatalogFilters? _modelFilters;
  final _searchController = TextEditingController();
  final _searchFocus = FocusNode();
  String _query = '';
  bool _dirty = false;

  Future<bool> _canLeaveSection() async =>
      !_dirty || await showDiscardProviderChangesDialog(context);
  Future<void> _selectSection(
    String id, {
    ProviderLocation? provider,
    ModelCatalogFilters? filters,
    String? modelKey,
  }) async {
    if (id == _selectedId &&
        _provider == provider &&
        _modelFilters == filters &&
        _modelKey == modelKey) {
      return;
    }
    if (!await _canLeaveSection() || !mounted) return;
    setState(() {
      _dirty = false;
      _selectedId = id;
      _provider = provider;
      _modelFilters = filters;
      _modelKey = modelKey;
    });
  }

  Future<void> _returnToChat() async {
    if (await _canLeaveSection() && mounted) context.go('/');
  }

  @override
  void didUpdateWidget(covariant SettingsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialSection != widget.initialSection ||
        oldWidget.initialModel != widget.initialModel) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _selectSection(widget.initialSection, modelKey: widget.initialModel);
        }
      });
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final sections = settingsSections(l);
    final id = switch (_selectedId) {
      'diagnostics' || 'updates' => 'about',
      _ => _selectedId,
    };
    final active =
        sections.where((s) => s.id == id).firstOrNull ?? sections.first;
    final query = _query.trim().toLowerCase();
    final filtered = sections
        .where(
          (s) =>
              s.title.toLowerCase().contains(query) ||
              s.keywords.toLowerCase().contains(query),
        )
        .toList();
    final runtime = ref.watch(runtimeControllerProvider);
    return DesktopCommands(
      onSelectSettings: _selectSection,
      canLeaveSettings: _canLeaveSection,
      onFocusSettingsSearch: _searchFocus.requestFocus,
      child: Scaffold(
        backgroundColor: context.surfaces.sheet,
        body: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SettingsNavColumn(
              searchController: _searchController,
              searchFocus: _searchFocus,
              filtered: filtered,
              selectedId: active.id,
              onQueryChanged: (value) => setState(() => _query = value),
              onSelect: _selectSection,
              onBack: _returnToChat,
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!runtime.isConnected)
                    Material(
                      color: context.surfaces.subtle,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 8,
                        ),
                        child: Text(runtimeConnectionLabel(l, runtime.phase)),
                      ),
                    ),
                  Expanded(
                    child: KeyedSubtree(
                      key: ValueKey((
                        _selectedId,
                        _provider,
                        _modelFilters,
                        _modelKey,
                      )),
                      child: _buildPane(active.id, l),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPane(String id, AppLocalizations l) => switch (id) {
    'appearance' => const AppearancePane(),
    'providers' => ProvidersPane(
      onUnsavedChanges: (value) => _dirty = value,
      initialLocation: _provider,
      onModels: (location) =>
          _selectSection('models', provider: location, filters: _modelFilters),
      onBackToModels: _modelFilters == null
          ? null
          : () => _selectSection('models', filters: _modelFilters),
    ),
    'models' => ModelCatalogPane(
      initialOwner: _provider?.id,
      initialFilters: _provider == null ? _modelFilters : null,
      initialModel: _modelKey,
      onProviders: (filters) => _selectSection('providers', filters: filters),
      onBackToProvider: _provider == null
          ? null
          : () => _selectSection(
              'providers',
              provider: _provider,
              filters: _modelFilters,
            ),
    ),
    'prompts' => PromptsPane(onUnsavedChanges: (value) => _dirty = value),
    'mcp' => const McpPane(),
    'skills' => const SkillsPane(),
    'assistants' => const AssistantsPane(),
    'permissions' => const PermissionsPane(),
    'about' => SettingsContent(
      title: l.settingsAbout,
      children: [
        Row(
          children: [
            Image.asset('assets/brand/logo.png', height: 48, width: 48),
            const SizedBox(width: 14),
            Text(l.appName, style: Theme.of(context).textTheme.titleLarge),
          ],
        ),
        const SizedBox(height: 24),
        if (_selectedId == 'diagnostics') const DiagnosticsPane(),
        const UpdatesPane(),
        if (_selectedId != 'diagnostics') const DiagnosticsPane(),
      ],
    ),
    'network' => SettingsContent(
      title: l.advancedRuntimeTitle,
      children: const [AdvancedRuntimeSettingsCard()],
    ),
    'shortcuts' => const ShortcutsPane(),
    'resources' => const ResourcesPane(),
    'data' => const DataManagementPane(),
    _ => const PreferencesPane(),
  };
}
