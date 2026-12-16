import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/select.dart';
import '../../app/theme.dart';
import '../../app/tokens.dart';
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
  @override
  AdvancedRuntimeSettingsData build() {
    final api = ref.watch(runtimeApiProvider);
    if (api != null) Future.microtask(refresh);
    return const AdvancedRuntimeSettingsData();
  }

  Future<void> refresh() async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) return;
    final resp = await api.getJson('/api/settings/advanced');
    if (!ref.mounted) return;
    state = AdvancedRuntimeSettingsData.fromJson(
      resp['advanced'] as Map<String, dynamic>? ?? const {},
    );
  }

  Future<void> patch(Map<String, dynamic> body) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) return;
    final resp = await api.patchJson('/api/settings/advanced', body);
    if (!ref.mounted) return;
    state = AdvancedRuntimeSettingsData.fromJson(
      resp['advanced'] as Map<String, dynamic>? ?? const {},
    );
  }
}

/// 上下文压缩、Prompt 缓存、传输模式与代理配置卡片。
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
    final surfaces = context.surfaces;
    final data = ref.watch(advancedSettingsProvider);
    final notifier = ref.read(advancedSettingsProvider.notifier);
    if (!_synced && data.httpProxy.isNotEmpty) {
      _proxyCtrl.text = data.httpProxy;
      _synced = true;
    }

    return Material(
      color: surfaces.subtle,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(QingluanRadius.xl),
        side: BorderSide(color: surfaces.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.advancedRuntimeTitle,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.advancedCompaction),
              value: data.compactionEnabled,
              onChanged: (v) => notifier.patch({'compactionEnabled': v}),
            ),
            SwitchListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.advancedRetry),
              value: data.retryEnabled,
              onChanged: (v) => notifier.patch({'retryEnabled': v}),
            ),
            const SizedBox(height: 8),
            QingluanSelect<String>(
              value: data.cacheWarming,
              label: l10n.advancedCacheWarming,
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
            const SizedBox(height: 12),
            QingluanSelect<String>(
              value: data.transport,
              label: l10n.advancedTransport,
              options: const [
                QingluanSelectOption(value: 'auto', label: '自动（auto）'),
                QingluanSelectOption(value: 'sse', label: 'SSE 流式'),
                QingluanSelectOption(value: 'websocket', label: 'WebSocket'),
                QingluanSelectOption(
                  value: 'websocket-cached',
                  label: 'WebSocket（缓存会话）',
                ),
              ],
              onChanged: (v) => notifier.patch({'transport': v}),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _proxyCtrl,
                    decoration: InputDecoration(
                      isDense: true,
                      labelText: l10n.advancedProxy,
                      hintText: 'http://127.0.0.1:7890',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: () =>
                      notifier.patch({'httpProxy': _proxyCtrl.text.trim()}),
                  child: Text(l10n.save),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
