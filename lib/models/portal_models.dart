import '../utils/formatters.dart';

class PortalMetric {
  const PortalMetric({required this.label, required this.value});

  final String label;
  final String value;

  String get displayValue {
    final raw = value.trim();
    if (raw.isEmpty) return '—';
    if (label.contains('人数')) return '$raw 人';
    if (label.contains('门数')) return '$raw 门';
    if (label.contains('学时')) return '$raw 时';
    return raw;
  }
}

class PortalTodayClass {
  const PortalTodayClass({
    required this.courseName,
    required this.weekday,
    required this.session,
    required this.location,
    required this.teacherName,
    required this.teacherTitle,
    required this.weeks,
    required this.date,
    required this.department,
    required this.courseType,
    required this.schoolYear,
    required this.semester,
  });

  final String courseName;
  final String weekday;
  final String session;
  final String location;
  final String teacherName;
  final String teacherTitle;
  final String weeks;
  final String date;
  final String department;
  final String courseType;
  final String schoolYear;
  final String semester;

  factory PortalTodayClass.fromMap(Map<String, dynamic> map) {
    return PortalTodayClass(
      courseName: asString(map['course_name']),
      weekday: asString(map['class_xq']),
      session: asString(map['class_session']),
      location: asString(map['class_location']),
      teacherName: asString(map['teacher_name']),
      teacherTitle: asString(map['title']),
      weeks: asString(map['class_zc']),
      date: asString(map['class_date']),
      department: asString(map['department']),
      courseType: asString(map['course_type']),
      schoolYear: asString(map['school_year']),
      semester: asString(map['semester']),
    );
  }
}

class TimetableCourse {
  const TimetableCourse({
    required this.name,
    required this.weekday,
    required this.weekdayLabel,
    required this.startSection,
    required this.endSection,
    required this.location,
    required this.teacher,
  });

  final String name;
  final int weekday;
  final String weekdayLabel;
  final int startSection;
  final int endSection;
  final String location;
  final String teacher;

  String get sectionLabel => startSection >= endSection
      ? '第 $startSection 节'
      : '第 $startSection-$endSection 节';
}

class Timetable {
  const Timetable({
    required this.termLabel,
    required this.currentWeek,
    required this.totalWeeks,
    required this.courses,
  });

  final String termLabel;
  final int currentWeek;
  final int totalWeeks;
  final List<TimetableCourse> courses;

  bool get isEmpty => courses.isEmpty;

  List<TimetableCourse> coursesOn(int weekday) {
    final result = courses.where((course) => course.weekday == weekday).toList()
      ..sort((a, b) => a.startSection.compareTo(b.startSection));
    return result;
  }
}

/// `getXnxqzc` and `getWdkbxx` return the term descriptor and a list of
/// weekday groups, each holding the courses that meet on that weekday.
Timetable parseTimetable(Map<String, dynamic> termData, dynamic kbData) {
  final termLabel = [
    asString(termData['XN_DISPLAY']),
    asString(termData['XQ_DISPLAY']),
  ].where((value) => value.isNotEmpty).join(' ');

  final courses = <TimetableCourse>[];
  final seen = <String>{};
  for (final group in asMapList(kbData)) {
    final groupDay = asInt(group['day']);
    for (final raw in asMapList(group['kcxx'])) {
      final name = asString(raw['KCMC']).trim();
      if (name.isEmpty) continue;
      final rawDay = groupDay >= 1 && groupDay <= 7
          ? groupDay
          : asInt(raw['XQJ']);
      if (rawDay < 1 || rawDay > 7) continue;
      final start = asInt(raw['KSJC']);
      final end = asInt(raw['JSJC'], fallback: start);
      if (start <= 0) continue;
      if (!seen.add('$rawDay|$start|$end|$name')) continue;
      final label = asString(raw['XQJMC']).trim();
      courses.add(
        TimetableCourse(
          name: name,
          weekday: rawDay,
          weekdayLabel: label.isEmpty ? weekdayNames[rawDay - 1] : label,
          startSection: start,
          endSection: end,
          location: asString(
            raw['JSDM_1_DISPLAY'],
            fallback: asString(raw['JSDM']),
          ).trim(),
          teacher: asString(raw['SKLS']).trim(),
        ),
      );
    }
  }
  courses.sort((a, b) {
    final byDay = a.weekday.compareTo(b.weekday);
    return byDay != 0 ? byDay : a.startSection.compareTo(b.startSection);
  });

  return Timetable(
    termLabel: termLabel,
    currentWeek: asInt(termData['DQZC']),
    totalWeeks: asInt(termData['ZZC']),
    courses: courses,
  );
}

List<Map<String, dynamic>> asMapList(dynamic value) {
  if (value is! List) return const [];
  final result = <Map<String, dynamic>>[];
  for (final item in value) {
    if (item is Map) result.add(Map<String, dynamic>.from(item));
  }
  return result;
}

List<PortalMetric> parsePortalMetrics(Map<String, dynamic> data) {
  final metrics = <PortalMetric>[];
  final seen = <String>{};
  for (final value in data.values) {
    if (value is! List) continue;
    for (final item in value) {
      if (item is! Map) continue;
      final map = Map<String, dynamic>.from(item);
      final label = asString(map['category_name']).trim();
      final number = asString(map['num']).trim();
      if (label.isEmpty || number.isEmpty) continue;
      if (!seen.add('$label|$number')) continue;
      metrics.add(PortalMetric(label: label, value: number));
    }
  }
  return metrics;
}

List<PortalTodayClass> parsePortalClasses(Map<String, dynamic> data) {
  return asMapList(data['kbList1'])
      .map(PortalTodayClass.fromMap)
      .toList();
}
