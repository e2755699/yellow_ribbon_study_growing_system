import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:stream_transform/stream_transform.dart';

import '../../model/roster/roster_command_failure.dart';
import '../../model/roster/roster_models.dart';
import '../../model/student/student_grade.dart';
import '../../repo/roster_repository.dart';

enum SystemSettingsStatus { loading, ready, denied, error }

/// 系統設定（FB-A10 #51）。目前只有「年級升級日（開學日）」。
class SystemSettingsState {
  final SystemSettingsStatus status;
  final SchoolYearStart saved, draft;
  final bool saving;
  final String? error;
  final String today;
  const SystemSettingsState(
      {this.status = SystemSettingsStatus.loading,
      this.saved = SchoolYearStart.fallback,
      this.draft = SchoolYearStart.fallback,
      this.saving = false,
      this.error,
      required this.today});

  bool get dirty => draft != saved;

  SystemSettingsState copyWith(
          {SystemSettingsStatus? status,
          SchoolYearStart? saved,
          SchoolYearStart? draft,
          bool? saving,
          String? error,
          bool clearError = false}) =>
      SystemSettingsState(
          status: status ?? this.status,
          saved: saved ?? this.saved,
          draft: draft ?? this.draft,
          saving: saving ?? this.saving,
          error: clearError ? null : error ?? this.error,
          today: today);
}

const _retry = '儲存失敗，請檢查網路後再試一次。修改仍保留。';

class SystemSettingsCubit extends Cubit<SystemSettingsState> {
  final RosterRepository repository;
  StreamSubscription<Object?>? _subscription;

  SystemSettingsCubit(this.repository, {String? today})
      : super(SystemSettingsState(today: today ?? BusinessDate.today().value));

  /// 訂閱權限與開學日；另一台 iPad 改了設定會即時更新。
  void start() {
    _subscription?.cancel();
    _subscription = repository
        .watchAccess()
        .combineLatest(repository.watchSchoolYearStart(),
            (access, start) => (access: access, start: start))
        .listen((value) {
      if (value.access?.isManager != true) {
        emit(state.copyWith(status: SystemSettingsStatus.denied));
        return;
      }
      // 正在編輯時不覆蓋草稿；沒有修改時跟著雲端更新。
      emit(state.copyWith(
          status: SystemSettingsStatus.ready,
          saved: value.start,
          draft: state.dirty ? state.draft : value.start));
    }, onError: (Object error) {
      emit(state.copyWith(
          status: SystemSettingsStatus.error, error: '讀取設定失敗，請檢查網路後重新開啟此頁。'));
    });
  }

  void pick(SchoolYearStart start) =>
      emit(state.copyWith(draft: start, clearError: true));

  Future<bool> save() async {
    if (state.saving) return false;
    if (!state.dirty) return true;
    final draft = state.draft;
    emit(state.copyWith(saving: true, clearError: true));
    try {
      await repository.saveSchoolYearStart(draft);
      emit(state.copyWith(saving: false, saved: draft));
      return true;
    } on RosterCommandFailure catch (error) {
      // 重複寫入同一個設定沒有副作用，所以除了權限問題都請使用者直接重試。
      emit(state.copyWith(
          saving: false,
          error: const {'permission-denied', 'unauthenticated'}
                  .contains(error.code)
              ? error.message
              : _retry));
    } catch (_) {
      emit(state.copyWith(saving: false, error: _retry));
    }
    return false;
  }

  @override
  Future<void> close() async {
    await _subscription?.cancel();
    return super.close();
  }
}
