import 'package:material_ui/material_ui.dart';

import '../models/portal_models.dart';
import '../theme/app_theme.dart';
import 'common.dart';

const _shortWeekdays = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];

class TimetableSection extends StatefulWidget {
  const TimetableSection({
    super.key,
    required this.future,
    required this.onRetry,
  });

  final Future<Timetable> future;
  final VoidCallback onRetry;

  @override
  State<TimetableSection> createState() => _TimetableSectionState();
}

class _TimetableSectionState extends State<TimetableSection> {
  int _weekday = DateTime.now().weekday;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Timetable>(
      future: widget.future,
      builder: (context, snapshot) {
        final timetable = snapshot.data;
        final subtitle = timetable == null || timetable.termLabel.isEmpty
            ? '来自信息门户 · 我的课表'
            : '${timetable.termLabel} · 第 ${timetable.currentWeek} 周';
        return SectionCard(
          title: '我的课表',
          subtitle: subtitle,
          trailing: timetable == null || timetable.isEmpty
              ? null
              : StatusPill(
                  label: '${timetable.courses.length} 门课程',
                  icon: Icons.menu_book_outlined,
                ),
          child: _buildBody(context, snapshot, timetable),
        );
      },
    );
  }

  Widget _buildBody(
    BuildContext context,
    AsyncSnapshot<Timetable> snapshot,
    Timetable? timetable,
  ) {
    if (snapshot.connectionState == ConnectionState.waiting &&
        timetable == null) {
      return const LoadingView(message: '正在加载我的课表…');
    }
    if (snapshot.hasError) {
      return ErrorStateView(
        title: '课表加载失败',
        message: displayError(snapshot.error),
        onRetry: widget.onRetry,
      );
    }
    if (timetable == null || timetable.isEmpty) {
      return const EmptyStateView(
        title: '本学期暂无课表',
        message: '当前学期还没有排课记录，可以下拉刷新后重试。',
        icon: Icons.event_busy_outlined,
      );
    }

    final courses = timetable.coursesOn(_weekday);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          child: Row(
            children: [
              for (var day = 1; day <= 7; day++) ...[
                _WeekdayChip(
                  label: _shortWeekdays[day - 1],
                  count: timetable.coursesOn(day).length,
                  selected: day == _weekday,
                  onTap: () => setState(() => _weekday = day),
                ),
                if (day != 7) const SizedBox(width: 8),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (courses.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              '${_shortWeekdays[_weekday - 1]}没有课程安排。',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          )
        else
          for (var i = 0; i < courses.length; i++) ...[
            _CourseRow(course: courses[i]),
            if (i != courses.length - 1) const Divider(height: 1),
          ],
      ],
    );
  }
}

class _WeekdayChip extends StatelessWidget {
  const _WeekdayChip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return ChoiceChip(
      label: Text(count == 0 ? label : '$label $count'),
      selected: selected,
      onSelected: (_) => onTap(),
      showCheckmark: false,
      labelStyle: TextStyle(
        fontSize: 13,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        color: selected ? palette.primary : palette.textSecondary,
      ),
    );
  }
}

class _CourseRow extends StatelessWidget {
  const _CourseRow({required this.course});

  final TimetableCourse course;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    final meta = [
      if (course.location.isNotEmpty) course.location,
      if (course.teacher.isNotEmpty) course.teacher,
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 86,
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
            decoration: BoxDecoration(
              color: palette.surfaceMuted,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              course.sectionLabel,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: palette.primary,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  course.name,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    fontSize: 14.5,
                    height: 1.4,
                  ),
                ),
                if (meta.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    meta,
                    style: theme.textTheme.bodySmall?.copyWith(fontSize: 12.5),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
