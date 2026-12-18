import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/select.dart';
import '../../app/v4_surface.dart';
import '../../core/runtime/runtime_providers.dart';
import '../../l10n/generated/app_localizations.dart';

class AdvancedRuntimeSettingsData {
  const AdvancedRuntimeSettingsData({
    this.compactionEnabled = true,
    this.compactionReserveTokens = 16384,
    this.compactionKeepRecentTokens = 20000,
    this.cacheWarming = 'off',
    this.transport = 'auto',
    this.retryEnabled = true,
    this.retryMaxRetries = 3,
    this.httpProxy = '',
  });

  final bool compactionEnabled;
  final int compactionReserveTokens;
  final int compactionKeepRecentTokens;
  final String cacheWarming;
  final String transport;
  final bool retryEnabled;
  final int retryMaxRetries;
  final String httpProxy;

  factory AdvancedRuntimeSettingsData.fromJson(Map<String, dynamic> json) {
    return AdvancedRuntimeSettingsData(
      compactionEnabled: json['compactionEnabled'] as bool? ?? true,
      compactionReserveTokens:
          (json['compactionReserveTokens'] as num?)?.toInt() ?? 16384,
      compactionKeepRecentTokens:
          (json['compactionKeepRecentTokens'] as num?)?.toInt() ?? 20000,
      cacheWarming: json['cacheWarming'] as String? ?? 'off',
      transport: json['transport'] as String? ?? 'auto',
      retryEnabled: json['retryEnabled'] as bool? ?? true,
      retryMaxRetries: (json['retryMaxRetries'] as num?)?.toInt() ?? 3,
      httpProxy: json['httpProxy'] as String? ?? '',
    );
  }
}

final advancedSettingsProvider =
    NotifierProvider<AdvancedSettingsNotifier, AdvancedRuntimeSettingsData>(
      AdvancedSettingsNotifier.new,
    );

class AdvancedSettingsNotifier extends Notifier<AdvancedRuntimeSettingsData> {
  int _generation = 0;

  @override
  AdvancedRuntimeSettingsData build() {
    final api = ref.watch(runtimeApiProvider);
    _generation += 1;
    if (api != null) Future.microtask(refresh);
    return const AdvancedRuntimeSettingsData();
  }

  Future<void> refresh() async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) return;
    final generation = ++_generation;
    final resp = await api.getJson('/api/settings/advanced');
    if (!ref.mounted ||
        _generation != generation ||
        ref.read(runtimeApiProvider) != api) {
      return;
    }
    state = AdvancedRuntimeSettingsData.fromJson(
      resp['advanced'] as Map<String, dynamic>? ?? const {},
    );
  }

  Future<void> patch(Map<String, dynamic> body) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) return;
    final generation = ++_generation;
    final resp = await api.patchJson('/api/settings/advanced', body);
    if (!ref.mounted ||
        _generation != generation ||
        ref.read(runtimeApiProvider) != api) {
      return;
    }
    state = AdvancedRuntimeSettingsData.fromJson(
      resp['advanced'] as Map<String, dynamic>? ?? const {},
    );
  }
}

/// 上下文压缩、Prompt 缓存、传输模式与代理配置（v4 扁平分组列表 + 外置标签）。
class AdvancedRuntimeSettingsCard extends ConsumerStatefulWidget {
  const AdvancedRuntimeSettingsCard({super.key});

  @override
  ConsumerState<AdvancedRuntimeSettingsCard> createState() =>
      _AdvancedRuntimeSettingsCardState();
}

class _AdvancedRuntimeSettingsCardState
    extends ConsumerState<AdvancedRuntimeSettingsCard> {
  final _proxyCtrl = TextEditingController();
  bool _synced = false;

  @override
  void dispose() {
    _proxyCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final data = ref.watch(advancedSettingsProvider);
    final notifier = ref.read(advancedSettingsProvider.notifier);
    if (!_synced && data.httpProxy.isNotEmpty) {
      _proxyCtrl.text = data.httpProxy;
      _synced = true;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        V4SectionTitle(text: l10n.advancedRuntimeTitle),
        const SizedBox(height: 10),
        V4FlatList(
          children: [
            V4FlatRow(
              title: Text(l10n.advancedCompaction),
              trailing: Switch(
                value: data.compactionEnabled,
                onChanged: (v) => notifier.patch({'compactionEnabled': v}),
              ),
            ),
            V4FlatRow(
              title: Text(l10n.advancedRetry),
              trailing: Switch(
                value: data.retryEnabled,
                onChanged: (v) => notifier.patch({'retryEnabled': v}),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  V4FieldGroup(
                    label: l10n.advancedCacheWarming,
                    child: QingluanSelect<String>(
                      value: data.cacheWarming,
                      options: [
                        QingluanSelectOption(
                          value: 'off',
                          label: l10n.advancedCacheOff,
                        ),
                        QingluanSelectOption(
                          value: 'streaming',
                          label: l10n.advancedCacheStreaming,
                        ),
                        QingluanSelectOption(
                          value: 'idle',
                          label: l10n.advancedCacheIdle,
                        ),
                      ],
                      onChanged: (v) => notifier.patch({'cacheWarming': v}),
                    ),
                  ),
                  const SizedBox(height: 12),
                  V4FieldGroup(
                    label: l10n.advancedTransport,
                    child: QingluanSelect<String>(
                      value: data.transport,
                      options: const [
                        QingluanSelectOption(value: 'auto', label: '自动（auto）'),
                        QingluanSelectOption(value: 'sse', label: 'SSE 流式'),
                        QingluanSelectOption(
                          value: 'websocket',
                          label: 'WebSocket',
                        ),
                        QingluanSelectOption(
                          value: 'websocket-cached',
                          label: 'WebSocket（缓存会话）',
                        ),
                      ],
                      onChanged: (v) => notifier.patch({'transport': v}),
                    ),
                  ),
                  const SizedBox(height: 12),
                  V4FieldGroup(
                    label: l10n.advancedProxy,
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _proxyCtrl,
                            decoration: const InputDecoration(
                              isDense: true,
                              hintText: 'http://127.0.0.1:7890',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          onPressed: () => notifier.patch({
                            'httpProxy': _proxyCtrl.text.trim(),
                          }),
                          child: Text(l10n.save),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}
