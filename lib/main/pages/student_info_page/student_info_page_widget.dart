import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../backend/firebase_analytics/analytics.dart';
import '../../../design_system/presentation/system_theme_scope.dart';
import '../../../design_system/presentation/components/system_page.dart';
import '../../../domain/bloc/student_cubit/student_cubit.dart';
import '../../../domain/enum/operate.dart';
import '../../../flutter_flow/nav/nav.dart';
import '../../components/student_info/student_info_card.dart';
import '../../components/student_info/student_order_editor.dart';
import 'student_directory_view.dart';

class StudentInfoPageWidget extends StatefulWidget {
  const StudentInfoPageWidget({super.key});
  @override
  State<StudentInfoPageWidget> createState() => StudentInfoPageWidgetState();
}

class StudentInfoPageWidgetState extends State<StudentInfoPageWidget> {
  final scaffoldKey = GlobalKey<ScaffoldState>();
  @override
  void initState() {
    super.initState();
    logFirebaseEvent('screen_view',
        parameters: {'screen_name': 'studentInfoPage'});
  }

  Future<void> _createStudent() async {
    await context
        .push('${YbRoute.studentDetail.routeName}/${Operate.create.name}/null');
    if (mounted) context.read<StudentsCubit>().load();
  }

  Future<void> _reorder(StudentsState state) {
    final cubit = context.read<StudentsCubit>();
    final site = state.sites
            .where((s) => s.id == state.orderLocationId)
            .firstOrNull
            ?.name ??
        '';
    return StudentOrderEditor.show(context,
        siteName: site,
        students: state.orderCandidates,
        onSave: cubit.saveOrder,
        onReset: state.usesManualOrder ? cubit.resetOrder : null);
  }

  @override
  Widget build(BuildContext context) => SystemThemeScope(
      builder: (context) => SystemPage(
          scaffoldKey: scaffoldKey,
          title: '學生資料',
          child: BlocBuilder<StudentsCubit, StudentsState>(
              builder: (context, state) => StudentDirectoryView(
                  state: state,
                  onCreate: state.canManage ? _createStudent : null,
                  onRetry: () => context.read<StudentsCubit>().load(),
                  onSearch: context.read<StudentsCubit>().search,
                  onLocation: context.read<StudentsCubit>().selectLocation,
                  onIncludeArchived:
                      context.read<StudentsCubit>().includeArchived,
                  // FB-A9：選定單一據點時才能調整順序（帳號只有一個據點時直接可用）。
                  onReorder: state.canReorder &&
                          state.orderLocationId.isNotEmpty &&
                          state.orderCandidates.length > 1
                      ? () => _reorder(state)
                      : null,
                  itemBuilder: (student, compact) => StudentInfoCard(
                      key: ValueKey(student.id),
                      student: student,
                      canManage: state.canManage,
                      ribbonCount: state.counts[student.id]?.unusedCount,
                      compact: compact)))));
}
