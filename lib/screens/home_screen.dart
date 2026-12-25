import 'package:material_ui/material_ui.dart';

import '../models/portal_models.dart';
import '../services/ehall_api.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/common.dart';
import '../widgets/timetable_view.dart';
import 'notice_detail_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.state});

  final AppState state;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late Future<NoticePage> _noticesFuture;
  late Future<Timetable> _timetableFuture;

  @override
  void initState() {
    super.initState();
    _noticesFuture = _loadRecentNotices();
    _timetableFuture = _loadTimetable();
  }

  Future<NoticePage> _loadRecentNotices() {
    return widget.state.ehall.fetchNotices(columnId: '', page: 1, pageSize: 4);
  }

  Future<Timetable> _loadTimetable() {
    return widget.state.ehall.fetchTimetable(widget.state.user?.account ?? '');
  }

  void _reloadTimetable() {
    setState(() {
      _timetableFuture = _loadTimetable();
    });
  }

  Future<void> _refresh() async {
    setState(() {
      _noticesFuture = _loadRecentNotices();
      _timetableFuture = _loadTimetable();
    });
    for (final future in <Future<Object>>[_noticesFuture, _timetableFuture]) {
      try {
        await future;
      } catch (_) {
        // Each section renders its own inline error state.
      }
    }
  }

  void _go(int section) => widget.state.goTo(section);

  @override
  Widget build(BuildContext context) {
    final user = widget.state.user;
    final name = (user?.name.trim().isNotEmpty ?? false)
        ? user!.name.trim()
        : (user?.account ?? '同学');
    final account = user?.account ?? '';
    final category = user?.categoryName ?? '';
    final now = DateTime.now();

    final tiles = [
      _QuickTileData(
        Icons.campaign_outlined,
        '通知公告',
        '校内通知与新闻',
        const Color(0xFF1558A6),
        const Color(0xFFEAF2FC),
        AppState.sectionNotices,
      ),
      _QuickTileData(
        Icons.grid_view_rounded,
        '办事大厅',
        '服务事项与指南',
        const Color(0xFF0F7B6C),
        const Color(0xFFE7F6F2),
        AppState.sectionHall,
      ),
      _QuickTileData(
        Icons.school_outlined,
        '教务系统',
        '选课、成绩与考务',
        const Color(0xFF9A5B13),
        const Color(0xFFFDF3E4),
        AppState.sectionAcademic,
      ),
      _QuickTileData(
        Icons.insights_outlined,
        '数据门户',
        '课表、食堂与校园数据',
        const Color(0xFF6B46C1),
        const Color(0xFFF1ECFB),
        AppState.sectionData,
      ),
      _QuickTileData(
        Icons.calendar_month_outlined,
        '校历',
        '教学安排与校历',
        const Color(0xFFB4423A),
        const Color(0xFFFBEDEC),
        AppState.sectionCalendar,
      ),
      _QuickTileData(
        Icons.directions_run_rounded,
        '体育系统',
        '课外锻炼公里数',
        const Color(0xFF1D6FA5),
        const Color(0xFFE8F4FB),
        AppState.sectionSports,
      ),
    ];

    return PageScrollView(
      onRefresh: _refresh,
      children: [
        GradientHero(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 22),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${_greeting(now)}, $name',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 23,
                        fontWeight: FontWeight.w800,
                        height: 1.25,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      '${formatIsoDate(now)} · ${weekdayLabel(now)}',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.8),
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (account.isNotEmpty || category.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          if (account.isNotEmpty)
                            _HeroBadge(
                              icon: Icons.badge_outlined,
                              label: '账号 $account',
                            ),
                          if (category.isNotEmpty)
                            _HeroBadge(
                              icon: Icons.person_outline_rounded,
                              label: category,
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Container(
                width: 62,
                height: 62,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.28),
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  initialsFor(name),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 900
                ? 3
                : constraints.maxWidth >= 520
                    ? 3
                    : 2;
            const spacing = 12.0;
            final itemWidth =
                (constraints.maxWidth - spacing * (columns - 1)) / columns;
            return Wrap(
              spacing: spacing,
              runSpacing: spacing,
              children: [
                for (final tile in tiles)
                  SizedBox(
                    width: itemWidth,
                    child: _QuickTile(
                      data: tile,
                      onTap: () => _go(tile.section),
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 20),
        TimetableSection(
          future: _timetableFuture,
          onRetry: _reloadTimetable,
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: '最新通知',
          subtitle: '来自信息门户的近期公告',
          trailing: TextButton(
            onPressed: () => _go(AppState.sectionNotices),
            child: const Text('查看全部'),
          ),
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
          child: FutureBuilder<NoticePage>(
            future: _noticesFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting &&
                  !snapshot.hasData) {
                return const LoadingView(message: '正在加载最新通知…');
              }
              if (snapshot.hasError) {
                return ErrorStateView(
                  title: '通知加载失败',
                  message: displayError(snapshot.error),
                  onRetry: _refresh,
                );
              }
              final items = snapshot.data?.items ?? const <NoticeItem>[];
              if (items.isEmpty) {
                return const EmptyStateView(
                  title: '暂时没有通知',
                  icon: Icons.notifications_none_rounded,
                );
              }
              return Column(
                children: [
                  for (var i = 0; i < items.length; i++) ...[
                    _NoticePreviewRow(
                      item: items[i],
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => NoticeDetailScreen(
                              state: widget.state,
                              item: items[i],
                            ),
                          ),
                        );
                      },
                    ),
                    if (i != items.length - 1)
                      const Divider(height: 1, indent: 2),
                  ],
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Icon(
              Icons.info_outline_rounded,
              size: 14,
              color: context.palette.textSecondary,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'BLCU One 是非官方校园服务聚合客户端，不代表学校任何部门。',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ],
        ),
      ],
    );
  }

  String _greeting(DateTime date) {
    final hour = date.hour;
    if (hour < 6) return '夜深了';
    if (hour < 12) return '上午好';
    if (hour < 14) return '中午好';
    if (hour < 18) return '下午好';
    return '晚上好';
  }
}

class _QuickTileData {
  const _QuickTileData(
    this.icon,
    this.title,
    this.subtitle,
    this.color,
    this.background,
    this.section,
  );

  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final Color background;
  final int section;
}

class _QuickTile extends StatelessWidget {
  const _QuickTile({required this.data, required this.onTap});

  final _QuickTileData data;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    final isDark = theme.brightness == Brightness.dark;
    final iconColor = isDark
        ? Color.lerp(data.color, Colors.white, 0.42)!
        : data.color;
    return Material(
      color: palette.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: palette.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: isDark
                          ? iconColor.withValues(alpha: 0.16)
                          : data.background,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(data.icon, size: 20, color: iconColor),
                  ),
                  const Spacer(),
                  Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 12,
                    color: palette.textMuted,
                  ),
                ],
              ),
              const SizedBox(height: 13),
              Text(
                data.title,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                data.subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeroBadge extends StatelessWidget {
  const _HeroBadge({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: Colors.white.withValues(alpha: 0.92)),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.95),
              fontSize: 12,
              fontWeight: FontWeight.w500,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}

class _NoticePreviewRow extends StatelessWidget {
  const _NoticePreviewRow({required this.item, required this.onTap});

  final NoticeItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              item.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
                fontSize: 14.5,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                if (item.isTop) ...[
                  const StatusPill(
                    label: '置顶',
                    color: Color(0xFFC4402F),
                    icon: Icons.push_pin_outlined,
                  ),
                  const SizedBox(width: 7),
                ],
                if (item.column.isNotEmpty) ...[
                  Flexible(
                    child: Text(
                      item.column,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: palette.primary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Text(
                  item.date,
                  style: theme.textTheme.bodySmall?.copyWith(fontSize: 11.5),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
