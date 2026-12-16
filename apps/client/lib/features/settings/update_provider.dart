import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'update_service.dart';
import 'update_models.dart';

enum UpdatePhase {
  idle,
  checking,
  noReleases,
  upToDate,
  available,
  downloading,
  downloaded,
  error,
}

class UpdateState {
  const UpdateState({
    this.phase = UpdatePhase.idle,
    this.release,
    this.progress,
    this.downloaded,
    this.error,
    this.noticeVisible = false,
  });

  final UpdatePhase phase;
  final UpdateRelease? release;
  final double? progress;
  final DownloadedUpdate? downloaded;
  final String? error;
  final bool noticeVisible;
}

final updateServiceProvider = Provider<UpdateService>((ref) {
  final service = UpdateService();
  ref.onDispose(service.close);
  return service;
});

final updateControllerProvider =
    NotifierProvider<UpdateController, UpdateState>(UpdateController.new);

class UpdateController extends Notifier<UpdateState> {
  bool _checking = false;
  bool _downloading = false;

  @override
  UpdateState build() => const UpdateState();

  Future<void> checkForUpdates({bool notifyOnAvailable = false}) async {
    if (_checking || _downloading) return;
    _checking = true;
    state = const UpdateState(phase: UpdatePhase.checking);
    try {
      final result = await ref.read(updateServiceProvider).checkForUpdate();
      final release = result.update;
      if (release == null) {
        state = UpdateState(
          phase: result.hasReleases
              ? UpdatePhase.upToDate
              : UpdatePhase.noReleases,
        );
        return;
      }
      state = UpdateState(
        phase: UpdatePhase.available,
        release: release,
        noticeVisible: notifyOnAvailable,
      );
      await downloadUpdate();
    } catch (error) {
      state = UpdateState(
        phase: UpdatePhase.error,
        error: _errorMessage(error),
      );
    } finally {
      _checking = false;
    }
  }

  Future<void> downloadUpdate() async {
    final release = state.release;
    if (release == null || _downloading) return;
    _downloading = true;
    state = UpdateState(
      phase: UpdatePhase.downloading,
      release: release,
      progress: 0,
      noticeVisible: state.noticeVisible,
    );
    try {
      final downloaded = await ref
          .read(updateServiceProvider)
          .download(
            release,
            onProgress: (received, total) {
              state = UpdateState(
                phase: UpdatePhase.downloading,
                release: release,
                progress: total > 0
                    ? (received / total).clamp(0, 1).toDouble()
                    : null,
                noticeVisible: state.noticeVisible,
              );
            },
          );
      state = UpdateState(
        phase: UpdatePhase.downloaded,
        release: release,
        progress: 1,
        downloaded: downloaded,
        noticeVisible: state.noticeVisible,
      );
    } catch (error) {
      state = UpdateState(
        phase: UpdatePhase.error,
        release: release,
        error: _errorMessage(error),
        noticeVisible: state.noticeVisible,
      );
    } finally {
      _downloading = false;
    }
  }

  void dismissNotice() {
    state = UpdateState(
      phase: state.phase,
      release: state.release,
      progress: state.progress,
      downloaded: state.downloaded,
      error: state.error,
    );
  }

  String _errorMessage(Object error) =>
      error is UpdateException ? error.message : '更新操作失败，请稍后重试。';
}
