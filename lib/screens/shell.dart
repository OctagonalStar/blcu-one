import 'package:material_ui/material_ui.dart';

import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/brand_mark.dart';
import 'about_screen.dart';
import 'academic_screen.dart';
import 'calendar_screen.dart';
import 'data_portal_screen.dart';
import 'hall_screen.dart';
import 'home_screen.dart';
import 'library_screen.dart';
import 'more_screen.dart';
import 'notices_screen.dart';
import 'sports_screen.dart';

class Shell extends StatelessWidget {
  const Shell({super.key, required this.state});

  final AppState state;

  static const _sections = [
    _NavSpec(
      AppState.sectionHome,
      '首页',
      Icons.home_outlined,
      Icons.home_rounded,
    ),
    _NavSpec(
      AppState.sectionNotices,
      '通知公告',
      Icons.campaign_outlined,
      Icons.campaign_rounded,
    ),
    _NavSpec(
      AppState.sectionHall,
      '办事大厅',
      Icons.grid_view_outlined,
      Icons.grid_view_rounded,
    ),
    _NavSpec(
      AppState.sectionAcademic,
      '教务系统',
      Icons.school_outlined,
      Icons.school_rounded,
    ),
    _NavSpec(
      AppState.sectionData,
      '数据门户',
      Icons.insights_outlined,
      Icons.insights_rounded,
    ),
    _NavSpec(
      AppState.sectionCalendar,
      '校历',
      Icons.calendar_month_outlined,
      Icons.calendar_month_rounded,
    ),
    _NavSpec(
      AppState.sectionSports,
      '体育系统',
      Icons.directions_run_outlined,
      Icons.directions_run_rounded,
    ),
    _NavSpec(
      AppState.sectionLibrary,
      '图书馆',
      Icons.local_library_outlined,
      Icons.local_library_rounded,
    ),
    _NavSpec(
      AppState.sectionMore,
      '更多',
      Icons.more_horiz_rounded,
      Icons.more_horiz_rounded,
    ),
    _NavSpec(
      AppState.sectionAbout,
      '关于',
      Icons.info_outline_rounded,
      Icons.info_rounded,
    ),
  ];

  Widget _bodyFor(int section) {
    switch (section) {
      case AppState.sectionNotices:
        return NoticesScreen(state: state);
      case AppState.sectionHall:
        return HallScreen(state: state);
      case AppState.sectionAcademic:
        return AcademicScreen(state: state);
      case AppState.sectionData:
        return DataPortalScreen(state: state);
      case AppState.sectionCalendar:
        return CalendarScreen(state: state);
      case AppState.sectionSports:
        return SportsScreen(state: state);
      case AppState.sectionLibrary:
        return LibraryScreen(state: state);
      case AppState.sectionMore:
        return MoreScreen(state: state);
      case AppState.sectionAbout:
        return AboutScreen(state: state);
      case AppState.sectionHome:
      default:
        return HomeScreen(state: state);
    }
  }

  String _titleFor(int section) {
    for (final spec in _sections) {
      if (spec.section == section) return spec.label;
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final desktop = width >= 980;
    final body = _bodyFor(state.section);

    if (desktop) {
      return Scaffold(
        body: Row(
          children: [
            _DesktopSidebar(state: state, specs: _sections),
            const VerticalDivider(width: 1),
            Expanded(child: SafeArea(child: body)),
          ],
        ),
      );
    }

    final bottomIndex = state.section <= AppState.sectionData ? state.section : 5;
    final showBack = state.section == AppState.sectionCalendar ||
        state.section == AppState.sectionSports ||
        state.section == AppState.sectionLibrary ||
        state.section == AppState.sectionAbout;
    const bottomSpecs = [
      _NavSpec(
        AppState.sectionHome,
        '首页',
        Icons.home_outlined,
        Icons.home_rounded,
      ),
      _NavSpec(
        AppState.sectionNotices,
        '通知',
        Icons.campaign_outlined,
        Icons.campaign_rounded,
      ),
      _NavSpec(
        AppState.sectionHall,
        '大厅',
        Icons.grid_view_outlined,
        Icons.grid_view_rounded,
      ),
      _NavSpec(
        AppState.sectionAcademic,
        '教务',
        Icons.school_outlined,
        Icons.school_rounded,
      ),
      _NavSpec(
        AppState.sectionData,
        '数据',
        Icons.insights_outlined,
        Icons.insights_rounded,
      ),
      _NavSpec(
        AppState.sectionMore,
        '更多',
        Icons.more_horiz_rounded,
        Icons.more_horiz_rounded,
      ),
    ];

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            if (showBack)
              _SubpageBar(
                title: _titleFor(state.section),
                onBack: state.goBackToMore,
              ),
            Expanded(child: body),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: bottomIndex,
        onDestinationSelected: (index) {
          if (index == 5) {
            state.goTo(AppState.sectionMore);
          } else {
            state.goTo(index);
          }
        },
        destinations: [
          for (final spec in bottomSpecs)
            NavigationDestination(
              icon: Icon(spec.icon),
              selectedIcon: Icon(spec.selectedIcon),
              label: spec.label,
            ),
        ],
      ),
    );
  }
}

class _NavSpec {
  const _NavSpec(
    this.section,
    this.label,
    this.icon,
    this.selectedIcon,
  );

  final int section;
  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

class _DesktopSidebar extends StatelessWidget {
  const _DesktopSidebar({required this.state, required this.specs});

  final AppState state;
  final List<_NavSpec> specs;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    return Container(
      width: 222,
      color: palette.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 22, 16, 16),
            child: Row(
              children: [
                const BrandMark(size: 38),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'BLCU One',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          fontSize: 17,
                          letterSpacing: -0.2,
                        ),
                      ),
                      Text(
                        '校园服务聚合',
                        style: theme.textTheme.bodySmall?.copyWith(fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 10),
              children: [
                for (final spec in specs)
                  _SidebarItem(
                    spec: spec,
                    selected: state.section == spec.section,
                    onTap: () => state.goTo(spec.section),
                  ),
              ],
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: palette.success,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '非官方客户端',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'BLCU One 1.0.0',
                  style: theme.textTheme.bodySmall?.copyWith(fontSize: 11),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SidebarItem extends StatelessWidget {
  const _SidebarItem({
    required this.spec,
    required this.selected,
    required this.onTap,
  });

  final _NavSpec spec;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    final color = selected ? palette.primary : palette.textSecondary;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: Material(
        color: selected
            ? palette.primary.withValues(alpha: 0.14)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(11),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(11),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Icon(
                  selected ? spec.selectedIcon : spec.icon,
                  size: 20,
                  color: color,
                ),
                const SizedBox(width: 11),
                Text(
                  spec.label,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontSize: 13.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SubpageBar extends StatelessWidget {
  const _SubpageBar({required this.title, required this.onBack});

  final String title;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      height: 46,
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(bottom: BorderSide(color: palette.border)),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: '返回更多',
            onPressed: onBack,
            icon: const Icon(Icons.arrow_back_rounded, size: 20),
          ),
          Text(
            title,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ],
      ),
    );
  }
}
