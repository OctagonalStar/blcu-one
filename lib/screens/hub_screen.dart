import 'package:material_ui/material_ui.dart';

import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

class HubScreen extends StatelessWidget {
  const HubScreen({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final entries = [
      _HubEntry(
        icon: Icons.campaign_outlined,
        title: '通知公告',
        subtitle: '校园通知与新闻',
        color: const Color(0xFF1D6FA5),
        section: AppState.sectionNotices,
      ),
      _HubEntry(
        icon: Icons.grid_view_outlined,
        title: '办事大厅',
        subtitle: '服务事项与指南',
        color: const Color(0xFF2E7D66),
        section: AppState.sectionHall,
      ),
      _HubEntry(
        icon: Icons.insights_outlined,
        title: '数据门户',
        subtitle: '课表、食堂与校园数据',
        color: const Color(0xFF7A5C9E),
        section: AppState.sectionData,
      ),
      _HubEntry(
        icon: Icons.calendar_month_outlined,
        title: '校历',
        subtitle: '教学安排与校历',
        color: const Color(0xFFB4423A),
        section: AppState.sectionCalendar,
      ),
    ];

    return PageScrollView(
      children: [
        const PageHeader(title: '大厅'),
        SectionCard(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            children: [
              for (var i = 0; i < entries.length; i++) ...[
                if (i > 0) const Divider(height: 1),
                _HubTile(
                  entry: entries[i],
                  onTap: () => state.goTo(entries[i].section),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _HubEntry {
  const _HubEntry({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.section,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final int section;
}

class _HubTile extends StatelessWidget {
  const _HubTile({required this.entry, required this.onTap});

  final _HubEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: entry.color.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(entry.icon, size: 22, color: entry.color),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.title,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      entry.subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(fontSize: 12.5),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: palette.textSecondary,
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
