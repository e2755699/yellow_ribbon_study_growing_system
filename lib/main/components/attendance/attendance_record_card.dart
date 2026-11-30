import 'package:flutter/material.dart';
import '../../../design_system/presentation/components/system_pill_segment.dart';
import '../../../design_system/presentation/system_theme.dart';
import '../../../domain/enum/attendance_status.dart';
import '../../../domain/model/daily_attendance/student_daily_attendance_info.dart';
import '../roster/record_text_field.dart';

/// Production card. The legacy constructor only adapts its old notifier model;
/// all rendering and new production callers use the immutable data constructor.
class AttendanceRecordCard extends StatelessWidget {
  final StudentDailyAttendanceRecord? student;
  final ValueNotifier<AttendanceStatus>? attendStatusNotifier;
  final String? studentName;
  final AttendanceStatus? status;
  final String leaveReason;
  final ValueChanged<AttendanceStatus?>? onStatusChanged;
  final ValueChanged<String>? onReasonChanged;
  final String? notice;
  const AttendanceRecordCard(this.student,
      {super.key, required this.attendStatusNotifier})
      : studentName = null,
        status = null,
        leaveReason = '',
        onStatusChanged = null,
        onReasonChanged = null,
        notice = null;
  const AttendanceRecordCard.data(
      {super.key,
      required this.studentName,
      this.status,
      this.leaveReason = '',
      this.onStatusChanged,
      this.onReasonChanged,
      this.notice})
      : student = null,
        attendStatusNotifier = null;

  /// 點名可選的狀態。「校車缺席」依北區回饋（FB-A3 #34）不再提供；
  /// 舊紀錄若是校車缺席，仍列出該選項，讓老師看得到並改成其他狀態。
  static List<SystemPillOption<AttendanceStatus?>> optionsFor(
          AttendanceStatus? current) =>
      [
        const SystemPillOption(value: null, label: '未點名', toneKey: 'info'),
        for (final status in AttendanceStatus.values)
          if (status != AttendanceStatus.busAbsent ||
              current == AttendanceStatus.busAbsent)
            SystemPillOption(
                value: status, label: status.label, toneKey: status.toneKey),
      ];
  static List<SystemPillOption<AttendanceStatus?>> get statusOptions =>
      optionsFor(null);
  @override
  Widget build(BuildContext context) {
    if (student != null)
      return ValueListenableBuilder<AttendanceStatus>(
          valueListenable: attendStatusNotifier!,
          builder: (context, value, _) => AttendanceRecordCard.data(
              studentName: student!.name,
              status: value,
              leaveReason: student!.leaveReasonNotifier.value,
              onStatusChanged: (next) {
                if (next != null) attendStatusNotifier!.value = next;
              },
              onReasonChanged: (value) =>
                  student!.leaveReasonNotifier.value = value));
    final ds = SystemTheme.of(context),
        gap = SystemTheme.of(context).metric('spaceMedium');
    return Container(
        decoration: ds.cardDecoration,
        padding: EdgeInsets.all(gap),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: gap,
              runSpacing: gap / 2,
              children: [
                Text(studentName ?? '',
                    style: TextStyle(
                        fontSize: ds.metric('titleSize'),
                        fontWeight: FontWeight.w700,
                        color: ds.color('primaryText'))),
                AttendanceStatusChip(status),
              ]),
          SizedBox(height: gap),
          SystemPillSegment<AttendanceStatus?>(
              options: optionsFor(status),
              selected: status,
              onChanged: onStatusChanged,
              dense: true),
          if (status == AttendanceStatus.leave) ...[
            SizedBox(height: gap),
            _LeaveReasonPicker(value: leaveReason, onChanged: onReasonChanged),
          ],
          if (notice != null) ...[
            SizedBox(height: gap / 2),
            Text(notice!,
                style: TextStyle(
                    fontSize: ds.metric('labelSize'),
                    color: ds.color('secondaryText'))),
          ],
        ]));
  }
}

class AttendanceStatusChip extends StatelessWidget {
  const AttendanceStatusChip(this.status, {super.key});
  final AttendanceStatus? status;
  @override
  Widget build(BuildContext context) {
    final ds = SystemTheme.of(context), key = status?.toneKey ?? 'info';
    return Container(
        padding: EdgeInsets.symmetric(
            horizontal: ds.metric('spaceSmall') * 1.25,
            vertical: ds.metric('spaceSmall') * .75),
        decoration: ShapeDecoration(
            color: ds.statusSurface(key), shape: const StadiumBorder()),
        child: Text(status?.label ?? '未點名',
            style: TextStyle(
                fontSize: ds.metric('labelSize'),
                fontWeight: FontWeight.w700,
                color: ds.color('primaryText'))));
  }
}

/// 請假原因：事假、病假、喪假一鍵選取，「其他」才手動輸入（FB-A4 #35）。
/// 值仍存在原本的 `leaveReason` 字串，舊紀錄的自由文字顯示為「其他」。
class _LeaveReasonPicker extends StatefulWidget {
  const _LeaveReasonPicker({required this.value, this.onChanged});
  final String value;
  final ValueChanged<String>? onChanged;
  static const presets = ['事假', '病假', '喪假'];
  static const other = '其他';
  @override
  State<_LeaveReasonPicker> createState() => _LeaveReasonPickerState();
}

class _LeaveReasonPickerState extends State<_LeaveReasonPicker> {
  late bool _other = _isFreeText(widget.value);

  static bool _isFreeText(String value) =>
      value.isNotEmpty && !_LeaveReasonPicker.presets.contains(value);

  @override
  void didUpdateWidget(covariant _LeaveReasonPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value == oldWidget.value) return;
    if (_LeaveReasonPicker.presets.contains(widget.value)) {
      _other = false;
    } else if (widget.value.isNotEmpty) {
      _other = true;
    }
  }

  void _select(String? choice) {
    if (choice == _LeaveReasonPicker.other) {
      if (_other) return;
      setState(() => _other = true);
      widget.onChanged?.call('');
    } else if (choice != null) {
      setState(() => _other = false);
      widget.onChanged?.call(choice);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ds = SystemTheme.of(context), gap = ds.metric('spaceMedium');
    final selected = _other
        ? _LeaveReasonPicker.other
        : (_LeaveReasonPicker.presets.contains(widget.value)
            ? widget.value
            : null);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('請假原因',
          style: TextStyle(
              fontSize: ds.metric('labelSize'),
              color: ds.color('secondaryText'))),
      SizedBox(height: gap / 4),
      SystemPillSegment<String?>(
          options: [
            for (final reason in [
              ..._LeaveReasonPicker.presets,
              _LeaveReasonPicker.other
            ])
              SystemPillOption(value: reason, label: reason, toneKey: 'info'),
          ],
          selected: selected,
          onChanged: widget.onChanged == null ? null : _select,
          dense: true),
      if (_other) ...[
        SizedBox(height: gap / 2),
        RecordTextField(
            value: widget.value, label: '其他請假原因', onChanged: widget.onChanged),
      ],
    ]);
  }
}
