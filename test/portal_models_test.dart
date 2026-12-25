import 'package:blcu_one/models/portal_models.dart';
import 'package:blcu_one/utils/formatters.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parses portal metrics and class rows from API maps', () {
    final metrics = parsePortalMetrics({
      'kckszmsList2': [
        {'category_name': '课程开设总门数', 'num': '687', 'type': '2'},
      ],
      'kckszxsList3': [
        {'category_name': '课程开设总学时', 'num': '56128', 'type': '3'},
      ],
    });
    expect(metrics.map((metric) => metric.label), [
      '课程开设总门数',
      '课程开设总学时',
    ]);
    expect(metrics.first.displayValue, '687 门');
    expect(metrics.last.displayValue, '56128 时');

    final classes = parsePortalClasses({
      'kbList1': [
        {
          'teacher_name': '成敏',
          'course_name': '《聊斋志异》鉴赏',
          'class_xq': '星期五',
          'class_session': '1-2',
          'class_location': '教四101',
          'title': '教授',
          'class_zc': '1-16',
          'department': '文学院',
        },
      ],
    });
    expect(classes, hasLength(1));
    expect(classes.first.teacherName, '成敏');
    expect(classes.first.session, '1-2');
    expect(classes.first.teacherTitle, '教授');
  });

  test('parses the personal timetable card payload', () {
    final timetable = parseTimetable(
      {
        'XN_DISPLAY': '2026-2027学年',
        'XQ_DISPLAY': '第一学期',
        'DQZC': 16,
        'ZZC': 25,
      },
      [
        {
          'day': '3',
          'kcxx': [
            {
              'KCMC': '阿语听力（一）',
              'KSJC': '3',
              'JSJC': '4',
              'JSDM_1_DISPLAY': '教五404',
              'SKLS': '周行',
              'XQJMC': '星期三',
              'XQJ': '3',
            },
          ],
        },
        {
          'day': '1',
          'kcxx': [
            {
              'KCMC': '实用基础阿拉伯语（三）',
              'KSJC': '1',
              'JSJC': '2',
              'JSDM': ' 教五213',
              'SKLS': '陆映波',
            },
            {'KCMC': '', 'KSJC': '1', 'JSJC': '2'},
          ],
        },
      ],
    );

    expect(timetable.termLabel, '2026-2027学年 第一学期');
    expect(timetable.currentWeek, 16);
    expect(timetable.totalWeeks, 25);
    expect(timetable.courses, hasLength(2));

    final monday = timetable.coursesOn(1).single;
    expect(monday.name, '实用基础阿拉伯语（三）');
    expect(monday.weekdayLabel, '星期一');
    expect(monday.location, '教五213');
    expect(monday.sectionLabel, '第 1-2 节');

    final wednesday = timetable.coursesOn(3).single;
    expect(wednesday.weekdayLabel, '星期三');
    expect(wednesday.teacher, '周行');
    expect(wednesday.sectionLabel, '第 3-4 节');
    expect(timetable.coursesOn(5), isEmpty);
  });

  test('formats dates consistently', () {
    expect(formatDisplayDate('2026-12-25 09:30:00'), '2026-12-25 09:30:00');
    expect(formatDisplayDate('2026-12-25'), '2026-12-25');
    expect(formatDisplayDate(''), '');
    expect(formatIsoDate(DateTime(2026, 3, 5)), '2026-03-05');
  });
}
