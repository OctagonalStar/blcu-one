import 'package:material_ui/material_ui.dart';

import '../models/portal_models.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

class TodayClassesScreen extends StatefulWidget {
  const TodayClassesScreen({
    super.key,
    required this.date,
    required this.classes,
  });

  final String date;
  final List<PortalTodayClass> classes;

  @override
  State<TodayClassesScreen> createState() => _TodayClassesScreenState();
}

class _TodayClassesScreenState extends State<TodayClassesScreen> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<PortalTodayClass> get _filtered {
    final query = _query.trim().toLowerCase();
    if (query.isEmpty) return widget.classes;
    return widget.classes.where((item) {
      return item.courseName.toLowerCase().contains(query) ||
          item.teacherName.toLowerCase().contains(query) ||
          item.location.toLowerCase().contains(query) ||
          item.weekday.toLowerCase().contains(query) ||
          item.department.toLowerCase().contains(query);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final insets = pageInsetsFor(MediaQuery.sizeOf(context).width);
    final palette = context.palette;
    final items = _filtered;
    return Scaffold(
      appBar: AppBar(title: const Text('今日课表')),
      body: Column(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(insets.left, 10, insets.right, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _searchController,
                  onChanged: (value) => setState(() { _query = value; }),
                  decoration: InputDecoration(
                    hintText: '搜索课程名称、教师、地点或开课单位',
                    prefixIcon: const Icon(Icons.search_rounded, size: 20),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            tooltip: '清除',
                            onPressed: () {
                              _searchController.clear();
                              setState(() { _query = ''; });
                            },
                            icon: const Icon(Icons.close_rounded, size: 19),
                          ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Icon(
                      Icons.calendar_today_outlined,
                      size: 14,
                      color: palette.textSecondary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${widget.date} · 共 ${widget.classes.length} 条排课记录',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const Spacer(),
                    if (_query.isNotEmpty)
                      Text(
                        '筛选出 ${items.length} 条',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: palette.primary,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: items.isEmpty
                ? EmptyStateView(
                    title: _query.isEmpty ? '当日暂无排课记录' : '没有匹配的课程',
                    message: _query.isEmpty
                        ? '所选日期没有查询到排课信息，可以切换其他日期查看。'
                        : '可以尝试更换关键词。',
                    icon: Icons.event_busy_outlined,
                  )
                : ListView.separated(
                    padding: EdgeInsets.fromLTRB(
                      insets.left,
                      6,
                      insets.right,
                      28,
                    ),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) =>
                        _ClassCard(item: items[index]),
                  ),
          ),
        ],
      ),
    );
  }
}

class _ClassCard extends StatelessWidget {
  const _ClassCard({required this.item});

  final PortalTodayClass item;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    return SectionCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  item.courseName.isEmpty ? '未命名课程' : item.courseName,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    height: 1.45,
                  ),
                ),
              ),
              if (item.teacherTitle.isNotEmpty) ...[
                const SizedBox(width: 8),
                StatusPill(
                  label: item.teacherTitle,
                  color: palette.neutral,
                ),
              ],
            ],
          ),
          const SizedBox(height: 9),
          Wrap(
            spacing: 12,
            runSpacing: 6,
            children: [
              _IconText(
                icon: Icons.person_outline_rounded,
                text: item.teacherName.isEmpty ? '教师待定' : item.teacherName,
              ),
              if (item.weekday.isNotEmpty || item.session.isNotEmpty)
                _IconText(
                  icon: Icons.schedule_rounded,
                  text: [
                    if (item.weekday.isNotEmpty) item.weekday,
                    if (item.session.isNotEmpty) '第 ${item.session} 节',
                  ].join(' '),
                ),
              if (item.location.isNotEmpty)
                _IconText(
                  icon: Icons.location_on_outlined,
                  text: item.location,
                ),
              if (item.weeks.isNotEmpty)
                _IconText(
                  icon: Icons.date_range_outlined,
                  text: '${item.weeks} 周',
                ),
            ],
          ),
          if (item.department.isNotEmpty) ...[
            const SizedBox(height: 7),
            Text(
              item.department,
              style: theme.textTheme.bodySmall?.copyWith(fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }
}

class _IconText extends StatelessWidget {
  const _IconText({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: palette.textSecondary),
        const SizedBox(width: 4),
        Text(
          text,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontSize: 12.5,
                color: palette.textSecondary,
              ),
        ),
      ],
    );
  }
}
