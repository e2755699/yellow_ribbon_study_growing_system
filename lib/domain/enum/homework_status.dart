/// 每日表現「課業完成度」（FB-A6 #37、FB-A12 #66）。存在 `homeworkStatus`，可以不選。
enum HomeworkStatus {
  allDone('全部完成'),
  notDone('未完成'),
  notBrought('缺帶'),
  noHomework('無功課');

  final String label;

  const HomeworkStatus(this.label);

  static HomeworkStatus? fromName(Object? name) =>
      HomeworkStatus.values.where((s) => s.name == name).firstOrNull;
}
