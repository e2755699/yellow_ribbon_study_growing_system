import 'package:flutter_bloc/flutter_bloc.dart';
import '../../model/roster/report_query.dart';

enum ReportAskStatus { idle, asking, unsupported, failed, ready }

class ReportAskState {
  const ReportAskState(
      {this.status = ReportAskStatus.idle, this.message, this.query});
  final ReportAskStatus status;

  /// 做不到的原因或服務失敗的說明。
  final String? message;

  /// [ReportAskStatus.ready] 時要開啟的報表；畫面開啟後呼叫 [ReportAskCubit.opened]。
  final ReportQuery? query;

  bool get asking => status == ReportAskStatus.asking;
}

/// 首頁「用一句話找報表」（WEB-A3）。只負責問 AI 與回報結果；開啟報表由畫面處理。
class ReportAskCubit extends Cubit<ReportAskState> {
  ReportAskCubit(this.interpreter) : super(const ReportAskState());
  final ReportQueryInterpreter interpreter;

  static const maxLength = 200;
  static const unavailableMessage = 'AI 暫時無法使用，請改用下方卡片的「查看報表」。';

  Future<void> ask(String question, ReportQueryContext context) async {
    final text = question.trim();
    if (text.isEmpty || state.asking) return;
    _emit(const ReportAskState(status: ReportAskStatus.asking));
    try {
      final answer = await interpreter.interpret(
          text.length > maxLength ? text.substring(0, maxLength) : text,
          context);
      _emit(switch (answer) {
        ReportAnswerReady(:final query) =>
          ReportAskState(status: ReportAskStatus.ready, query: query),
        ReportAnswerUnsupported(:final reason) =>
          ReportAskState(status: ReportAskStatus.unsupported, message: reason),
      });
    } catch (_) {
      _emit(const ReportAskState(
          status: ReportAskStatus.failed, message: unavailableMessage));
    }
  }

  /// 畫面已開啟報表；回到首頁時不再重開。
  void opened() => _emit(const ReportAskState());

  /// 使用者關掉提示訊息。
  void dismiss() => _emit(const ReportAskState());

  void _emit(ReportAskState next) {
    if (!isClosed) emit(next);
  }
}
