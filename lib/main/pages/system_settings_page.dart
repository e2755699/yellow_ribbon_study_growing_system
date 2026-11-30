import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../design_system/presentation/components/system_page.dart';
import '../../design_system/presentation/components/system_page_header.dart';
import '../../design_system/presentation/system_theme.dart';
import '../../design_system/presentation/system_theme_scope.dart';
import '../../domain/bloc/system_settings_cubit/system_settings_cubit.dart';
import '../components/settings/school_year_start_card.dart';

/// 系統設定頁（FB-A10 #51）。只有管理者（manager、owner）能開啟與儲存。
class SystemSettingsPage extends StatefulWidget {
  const SystemSettingsPage({super.key});

  @override
  State<SystemSettingsPage> createState() => _SystemSettingsPageState();
}

class _SystemSettingsPageState extends State<SystemSettingsPage> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  Widget build(BuildContext context) => SystemThemeScope(
      builder: (context) =>
          BlocBuilder<SystemSettingsCubit, SystemSettingsState>(
              builder: (context, state) {
            final cubit = context.read<SystemSettingsCubit>();
            final ds = SystemTheme.of(context);
            final gap = ds.metric('spaceMedium');
            return SystemPage(
              title: '系統設定',
              scaffoldKey: _scaffoldKey,
              // 有未儲存的修改時，返回會先詢問是否保存。
              onBeforeExit: state.dirty ? cubit.save : null,
              child: ListView(
                  padding: EdgeInsets.symmetric(vertical: gap),
                  children: [
                    const SystemPageHeader(
                        title: '系統設定', subtitle: '只有管理者看得到。儲存後會即時套用到所有 iPad。'),
                    SizedBox(height: gap),
                    switch (state.status) {
                      SystemSettingsStatus.loading => const Padding(
                          padding: EdgeInsets.all(48),
                          child: Center(child: CircularProgressIndicator())),
                      SystemSettingsStatus.denied => _message(
                          context, Icons.lock_outline, '只有管理者可以查看與修改系統設定。'),
                      SystemSettingsStatus.error => _message(context,
                          Icons.cloud_off_outlined, state.error ?? '讀取設定失敗。'),
                      SystemSettingsStatus.ready => SchoolYearStartCard(
                          saved: state.saved,
                          draft: state.draft,
                          today: state.today,
                          saving: state.saving,
                          error: state.error,
                          onChanged: cubit.pick,
                          onSave: () async {
                            if (await cubit.save() && context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('年級升級日已儲存')));
                            }
                          }),
                    },
                  ]),
            );
          }));

  Widget _message(BuildContext context, IconData icon, String message) {
    final ds = SystemTheme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48),
      child: Column(children: [
        Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
                color: ds.surfaceTone(100), shape: BoxShape.circle),
            child: Icon(icon, size: 44, color: ds.brandTone(700))),
        SizedBox(height: ds.metric('spaceMedium')),
        Text(message,
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: ds.metric('bodySize'),
                color: ds.color('secondaryText'))),
      ]),
    );
  }
}
