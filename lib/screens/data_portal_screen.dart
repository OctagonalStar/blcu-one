import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../models/portal_models.dart';
import '../services/ehall_api.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/common.dart';
import 'today_classes_screen.dart';

class DataPortalScreen extends StatefulWidget {
  const DataPortalScreen({super.key, required this.state});

  final AppState state;

  @override
  State<DataPortalScreen> createState() => _DataPortalScreenState();
}

class _DataPortalScreenState extends State<DataPortalScreen> {
  String _date = todayIso();
  late Future<_ClassBundle> _classFuture;
  late Future<_DiningBundle> _diningFuture;
  late Future<_ReservationBundle> _reservationFuture;
  late Future<_EntryExitBundle> _entryExitFuture;
  late Future<_EmploymentBundle> _employmentFuture;

  EhallApi get _ehall => widget.state.ehall;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  void _loadAll() {
    _classFuture = _loadClasses();
    _diningFuture = _loadDining();
    _reservationFuture = _loadReservations();
    _entryExitFuture = _loadEntryExit();
    _employmentFuture = _loadEmployment();
  }

  Future<_ClassBundle> _loadClasses() async {
    final results = await Future.wait<Map<String, dynamic>>([
      _ehall.portalClassStats(),
      _ehall.portalTeacherTitles(),
      _ehall.portalTodayClasses(_date),
    ]);
    return _ClassBundle(
      metrics: parsePortalMetrics(results[0]),
      teacherTitles: parsePortalMetrics(results[1]),
      classes: parsePortalClasses(results[2]),
    );
  }

  Future<_DiningBundle> _loadDining() async {
    final results = await Future.wait<Map<String, dynamic>>([
      _ehall.portalDiningTraffic(),
      _ehall.portalMealSummary(),
    ]);
    final traffic = asMapList(results[0]['jcrcList1'])
        .map((item) => _DisplayEntry(
              label: asString(item['name'], fallback: '食堂'),
              value: asString(item['num']),
            ))
        .where((item) => item.value.isNotEmpty)
        .toList();
    final meals = asMapList(results[1]['jcqkList1'])
        .map((item) => _DisplayEntry(
              label: asString(item['meal'], fallback: '时段'),
              value: asString(item['num']),
            ))
        .where((item) => item.value.isNotEmpty)
        .toList();
    return _DiningBundle(traffic: traffic, meals: meals);
  }

  Future<_ReservationBundle> _loadReservations() async {
    final results = await Future.wait<dynamic>([
      _ehall.portalRoomReservations(_date),
      _ehall.portalVenueAvailability(_date),
      _ehall.fetchLibrarySeatAreas(),
      _ehall.fetchLibraryRoom(),
    ]);
    final roomData = results[0] as Map<String, dynamic>;
    final rooms = asMapList(roomData['kbList1'])
        .map((item) => _RoomInfo(
              name: asString(item['hysmc'], fallback: '会议室'),
              freeHours: asInt(item['kyysj']),
            ))
        .toList();
    final venueRaw = results[1] as List<Map<String, dynamic>>;
    final venues = venueRaw
        .map((item) => _VenueInfo(
              name: asString(item['nodeName'], fallback: '场馆'),
              remaining: asInt(item['leaveNum']),
            ))
        .toList();

    final floors = <_FloorInfo>[];
    final areas = results[2] as List<Map<String, dynamic>>;
    for (final area in areas) {
      final children = asMapList(area['children']);
      final nodes = children.isNotEmpty ? children : [area];
      for (final node in nodes) {
        final name = asString(node['name']).trim();
        if (name.isEmpty || name == '校区' || name == '校本部') continue;
        final total = asInt(node['totalCount']);
        final remain = asInt(node['remainCount']);
        if (total <= 0 && remain <= 0) continue;
        floors.add(_FloorInfo(name: name, total: total, remain: remain));
      }
    }
    final studyRoom = results[3] as Map<String, dynamic>;
    final studyTotal = asInt(studyRoom['total']);
    final studyUsed = asInt(studyRoom['used']);
    if (studyTotal > 0) {
      floors.add(
        _FloorInfo(
          name: '研讨室',
          total: studyTotal,
          remain: (studyTotal - studyUsed).clamp(0, studyTotal),
        ),
      );
    }
    return _ReservationBundle(rooms: rooms, floors: floors, venues: venues);
  }

  Future<_EntryExitBundle> _loadEntryExit() async {
    final results = await Future.wait<Map<String, dynamic>>([
      _ehall.portalEntryPeople(),
      _ehall.portalEntryVehicles(),
    ]);
    final peopleRows = asMapList(results[0]['jrList1']);
    final people =
        peopleRows.isEmpty ? <String, dynamic>{} : peopleRows.first;
    final vehicles = asMapList(results[1]['jrList1']);
    final inVehicles = vehicles.firstWhere(
      (item) => asString(item['type']) == '1',
      orElse: () => <String, dynamic>{},
    );
    final outVehicles = vehicles.firstWhere(
      (item) => asString(item['type']) == '2',
      orElse: () => <String, dynamic>{},
    );
    return _EntryExitBundle(
      monthVisitors: _withUnit(asString(people['total_rx_zrs']), '万人次'),
      todayIn: _withUnit(asString(people['jrrx_zrs']), '人'),
      todayInRate: _formatRate(asString(people['jrrx_rs_bfb'])),
      todayOut: _withUnit(asString(people['jrcx_zrs']), '人'),
      todayOutRate: _formatRate(asString(people['jrcx_rs_bfb'])),
      vehiclesIn: _withUnit(asString(inVehicles['car_num']), '辆'),
      vehiclesInRate: _formatRate(asString(inVehicles['bfb'])),
      vehiclesOut: _withUnit(asString(outVehicles['car_num']), '辆'),
      vehiclesOutRate: _formatRate(asString(outVehicles['bfb'])),
    );
  }

  Future<_EmploymentBundle> _loadEmployment() async {
    final results = await Future.wait<Map<String, dynamic>>([
      _ehall.portalEmploymentOverview(),
      _ehall.portalPostgraduateDestinations(),
      _ehall.portalOverseasDestinations(),
    ]);
    return _EmploymentBundle(
      overview: results[0],
      postgraduate: results[1],
      overseas: results[2],
    );
  }

  String _withUnit(String raw, String unit) {
    final value = raw.trim();
    if (value.isEmpty) return '—';
    return '$value $unit';
  }

  String _formatRate(String raw) {
    final value = raw.trim();
    if (value.isEmpty) return '';
    if (value.endsWith('%')) return value;
    return '$value%';
  }

  Future<void> _pickDate() async {
    final initial = DateTime.tryParse(_date) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020, 1, 1),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      helpText: '选择查询日期',
      cancelText: '取消',
      confirmText: '确定',
    );
    if (picked == null || !mounted) return;
    setState(() {
      _date = formatIsoDate(picked);
      _loadAll();
    });
  }

  void _resetToday() {
    final today = todayIso();
    if (_date == today) return;
    setState(() {
      _date = today;
      _loadAll();
    });
  }

  Future<void> _refresh() async {
    setState(_loadAll);
    await Future.wait<void>([
      _settle(_classFuture),
      _settle(_diningFuture),
      _settle(_reservationFuture),
      _settle(_entryExitFuture),
      _settle(_employmentFuture),
    ]);
  }

  Future<void> _settle(Future<dynamic> future) async {
    try {
      await future;
    } catch (_) {
      // Individual cards render their own error state.
    }
  }

  @override
  Widget build(BuildContext context) {
    final parsed = DateTime.tryParse(_date);
    return PageScrollView(
      onRefresh: _refresh,
      children: [
        PageHeader(
          title: '数据门户',
          subtitle: '校园运行数据、教学安排与公共服务信息',
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            StatusPill(
              label:
                  '$_date${parsed == null ? '' : ' · ${weekdayLabel(parsed)}'}',
              color: context.palette.primary,
              icon: Icons.calendar_today_outlined,
            ),
            if (_date != todayIso())
              TextButton(
                onPressed: _resetToday,
                child: const Text('回到今天'),
              ),
            OutlinedButton.icon(
              onPressed: _pickDate,
              icon: const Icon(Icons.date_range_outlined, size: 17),
              label: const Text('选择日期'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _PortalSection<_ClassBundle>(
          title: '今日课表',
          subtitle: '全校开课统计与 $_date 排课预览',
          future: _classFuture,
          onRetry: () => setState(() { _classFuture = _loadClasses(); }),
          builder: (context, bundle) =>
              _ClassContent(date: _date, bundle: bundle),
        ),
        const SizedBox(height: 16),
        _PortalSection<_DiningBundle>(
          title: '今日食堂',
          subtitle: '各食堂今日累计就餐人次与就餐时段分布',
          future: _diningFuture,
          onRetry: () => setState(() { _diningFuture = _loadDining(); }),
          builder: (context, bundle) => _DiningContent(bundle: bundle),
        ),
        const SizedBox(height: 16),
        _PortalSection<_ReservationBundle>(
          title: '预约信息',
          subtitle: '会议室、图书馆座位与场馆预约情况 · $_date',
          future: _reservationFuture,
          onRetry: () =>
              setState(() { _reservationFuture = _loadReservations(); }),
          builder: (context, bundle) =>
              _ReservationContent(bundle: bundle),
        ),
        const SizedBox(height: 16),
        _PortalSection<_EntryExitBundle>(
          title: '今日出入校',
          subtitle: '校园出入人次与车辆数据',
          future: _entryExitFuture,
          onRetry: () => setState(() { _entryExitFuture = _loadEntryExit(); }),
          builder: (context, bundle) => _EntryExitContent(bundle: bundle),
        ),
        const SizedBox(height: 16),
        _PortalSection<_EmploymentBundle>(
          title: '就业信息',
          subtitle: '毕业去向、境内升学与境外留学数据',
          future: _employmentFuture,
          onRetry: () => setState(() { _employmentFuture = _loadEmployment(); }),
          builder: (context, bundle) => _EmploymentContent(bundle: bundle),
        ),
      ],
    );
  }
}

class _PortalSection<T> extends StatelessWidget {
  const _PortalSection({
    required this.title,
    required this.subtitle,
    required this.future,
    required this.onRetry,
    required this.builder,
  });

  final String title;
  final String subtitle;
  final Future<T> future;
  final VoidCallback onRetry;
  final Widget Function(BuildContext context, T data) builder;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: title,
      subtitle: subtitle,
      child: FutureBuilder<T>(
        future: future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return LoadingView(message: '正在加载$title…');
          }
          if (snapshot.hasError) {
            return ErrorStateView(
              title: '$title加载失败',
              message: displayError(snapshot.error),
              onRetry: onRetry,
            );
          }
          if (!snapshot.hasData) {
            return const EmptyStateView(title: '暂无数据');
          }
          return builder(context, snapshot.data as T);
        },
      ),
    );
  }
}

class _ClassBundle {
  const _ClassBundle({
    required this.metrics,
    required this.teacherTitles,
    required this.classes,
  });

  final List<PortalMetric> metrics;
  final List<PortalMetric> teacherTitles;
  final List<PortalTodayClass> classes;
}

class _ClassContent extends StatelessWidget {
  const _ClassContent({required this.date, required this.bundle});

  final String date;
  final _ClassBundle bundle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (bundle.metrics.isNotEmpty)
          _MetricWrap(
            metrics: bundle.metrics
                .map((metric) => _DisplayMetric(
                      label: metric.label,
                      value: metric.displayValue,
                    ))
                .toList(),
          ),
        if (bundle.teacherTitles.isNotEmpty) ...[
          const SizedBox(height: 14),
          _SubHeading('各类型教师上课分布'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              for (final metric in bundle.teacherTitles)
                StatusPill(
                  label: '${metric.label} ${metric.value}',
                  color: palette.neutral,
                ),
            ],
          ),
        ],
        const SizedBox(height: 16),
        const Divider(),
        const SizedBox(height: 13),
        Row(
          children: [
            Expanded(child: _SubHeading('排课预览')),
            Text(
              '共 ${bundle.classes.length} 条',
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (bundle.classes.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 14),
            child: Text('所选日期暂无排课记录。'),
          )
        else ...[
          for (var i = 0; i < bundle.classes.length.clamp(0, 4); i++) ...[
            _ClassPreviewRow(item: bundle.classes[i]),
            if (i != bundle.classes.length.clamp(0, 4) - 1)
              const Divider(height: 1),
          ],
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => TodayClassesScreen(
                    date: date,
                    classes: bundle.classes,
                  ),
                ),
              );
            },
            icon: const Icon(Icons.list_alt_rounded, size: 18),
            label: Text('查看全部 ${bundle.classes.length} 条排课'),
          ),
        ],
      ],
    );
  }
}

class _ClassPreviewRow extends StatelessWidget {
  const _ClassPreviewRow({required this.item});

  final PortalTodayClass item;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final schedule = [
      if (item.weekday.isNotEmpty) item.weekday,
      if (item.session.isNotEmpty) '第 ${item.session} 节',
    ].join(' ');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  item.courseName.isEmpty ? '未命名课程' : item.courseName,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    fontSize: 14.5,
                  ),
                ),
              ),
              if (item.location.isNotEmpty) ...[
                const SizedBox(width: 8),
                Text(
                  item.location,
                  style: theme.textTheme.bodySmall?.copyWith(fontSize: 12.5),
                ),
              ],
            ],
          ),
          const SizedBox(height: 4),
          Text(
            [
              if (item.teacherName.isNotEmpty) item.teacherName,
              if (item.teacherTitle.isNotEmpty) item.teacherTitle,
              if (schedule.isNotEmpty) schedule,
              if (item.weeks.isNotEmpty) '${item.weeks} 周',
            ].join(' · '),
            style: theme.textTheme.bodySmall?.copyWith(fontSize: 12.5),
          ),
        ],
      ),
    );
  }
}

class _DisplayEntry {
  const _DisplayEntry({required this.label, required this.value});

  final String label;
  final String value;
}

class _DiningBundle {
  const _DiningBundle({required this.traffic, required this.meals});

  final List<_DisplayEntry> traffic;
  final List<_DisplayEntry> meals;
}

class _DiningContent extends StatelessWidget {
  const _DiningContent({required this.bundle});

  final _DiningBundle bundle;

  @override
  Widget build(BuildContext context) {
    final first = _BarList(
      title: '各食堂今日累计就餐人次',
      entries: bundle.traffic,
      unit: '人次',
    );
    final second = _BarList(
      title: '今日就餐时段人数分布',
      entries: bundle.meals,
      unit: '人次',
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 640) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: first),
              const SizedBox(width: 24),
              Expanded(child: second),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [first, const SizedBox(height: 16), second],
        );
      },
    );
  }
}

class _BarList extends StatelessWidget {
  const _BarList({
    required this.title,
    required this.entries,
    this.unit = '',
  });

  final String title;
  final List<_DisplayEntry> entries;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    double maxValue = 0;
    for (final entry in entries) {
      final value = double.tryParse(entry.value);
      if (value != null && value > maxValue) maxValue = value;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SubHeading(title),
        const SizedBox(height: 9),
        if (entries.isEmpty)
          Text('暂无数据', style: theme.textTheme.bodySmall)
        else
          for (final entry in entries) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          entry.label,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontSize: 12.5,
                            color: palette.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        unit.isEmpty
                            ? entry.value
                            : '${entry.value} $unit',
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontSize: 12.5,
                          color: palette.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      minHeight: 5,
                      value: maxValue > 0
                          ? ((double.tryParse(entry.value) ?? 0) / maxValue)
                              .clamp(0.0, 1.0)
                          : 0,
                      backgroundColor: palette.surfaceMuted,
                      color: palette.primary,
                    ),
                  ),
                ],
              ),
            ),
          ],
      ],
    );
  }
}

class _RoomInfo {
  const _RoomInfo({required this.name, required this.freeHours});

  final String name;
  final int freeHours;
}

class _FloorInfo {
  const _FloorInfo({
    required this.name,
    required this.total,
    required this.remain,
  });

  final String name;
  final int total;
  final int remain;
}

class _VenueInfo {
  const _VenueInfo({required this.name, required this.remaining});

  final String name;
  final int remaining;
}

class _ReservationBundle {
  const _ReservationBundle({
    required this.rooms,
    required this.floors,
    required this.venues,
  });

  final List<_RoomInfo> rooms;
  final List<_FloorInfo> floors;
  final List<_VenueInfo> venues;
}

class _ReservationContent extends StatelessWidget {
  const _ReservationContent({required this.bundle});

  final _ReservationBundle bundle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: _SubHeading('会议室预约情况')),
            Text(
              '空闲时长统计时段 8:00-18:00',
              style: theme.textTheme.bodySmall?.copyWith(fontSize: 11.5),
            ),
          ],
        ),
        const SizedBox(height: 9),
        if (bundle.rooms.isEmpty)
          Text('暂无会议室预约信息', style: theme.textTheme.bodySmall)
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final room in bundle.rooms)
                _StatusChipBox(
                  title: room.name,
                  status: '空闲 ${room.freeHours} 小时可预约',
                  color: room.freeHours > 0
                      ? palette.success
                      : palette.danger,
                ),
            ],
          ),
        const SizedBox(height: 16),
        _SubHeading('图书馆座位预约情况'),
        const SizedBox(height: 9),
        if (bundle.floors.isEmpty)
          Text('暂无图书馆座位信息', style: theme.textTheme.bodySmall)
        else
          Container(
            decoration: BoxDecoration(
              border: Border.all(color: palette.border),
              borderRadius: BorderRadius.circular(12),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (var i = 0; i < bundle.floors.length; i++) ...[
                  _FloorRow(floor: bundle.floors[i]),
                  if (i != bundle.floors.length - 1)
                    const Divider(height: 1),
                ],
              ],
            ),
          ),
        const SizedBox(height: 16),
        _SubHeading('场馆预约情况'),
        const SizedBox(height: 9),
        if (bundle.venues.isEmpty)
          Text('暂无场馆预约信息', style: theme.textTheme.bodySmall)
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final venue in bundle.venues)
                _StatusChipBox(
                  title: venue.name,
                  status: '空闲 ${venue.remaining} 张',
                  color: venue.remaining > 0
                      ? palette.success
                      : palette.danger,
                ),
            ],
          ),
      ],
    );
  }
}

class _StatusChipBox extends StatelessWidget {
  const _StatusChipBox({
    required this.title,
    required this.status,
    required this.color,
  });

  final String title;
  final String status;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: palette.surfaceAlt,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            style: theme.textTheme.bodySmall?.copyWith(
              color: palette.textPrimary,
              fontWeight: FontWeight.w600,
              fontSize: 12.5,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            status,
            style: theme.textTheme.bodySmall?.copyWith(
              color: color,
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _FloorRow extends StatelessWidget {
  const _FloorRow({required this.floor});

  final _FloorInfo floor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    final ratio =
        floor.total > 0 ? (floor.remain / floor.total).clamp(0.0, 1.0) : 0.0;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${floor.name}（共计 ${floor.total} 座）',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontSize: 12.8,
                    color: palette.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '空闲 ${floor.remain} 座位',
                style: theme.textTheme.bodySmall?.copyWith(
                  fontSize: 12.5,
                  color: palette.success,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              minHeight: 5,
              value: ratio,
              backgroundColor: palette.surfaceMuted,
              color: palette.success,
            ),
          ),
        ],
      ),
    );
  }
}

class _EntryExitBundle {
  const _EntryExitBundle({
    required this.monthVisitors,
    required this.todayIn,
    required this.todayInRate,
    required this.todayOut,
    required this.todayOutRate,
    required this.vehiclesIn,
    required this.vehiclesInRate,
    required this.vehiclesOut,
    required this.vehiclesOutRate,
  });

  final String monthVisitors;
  final String todayIn;
  final String todayInRate;
  final String todayOut;
  final String todayOutRate;
  final String vehiclesIn;
  final String vehiclesInRate;
  final String vehiclesOut;
  final String vehiclesOutRate;
}

class _EntryExitContent extends StatelessWidget {
  const _EntryExitContent({required this.bundle});

  final _EntryExitBundle bundle;

  @override
  Widget build(BuildContext context) {
    String rate(String value) {
      final text = value.trim();
      if (text.isEmpty) return '';
      return '较上一统计周期 $text';
    }

    final metrics = <_DisplayMetric>[
      _DisplayMetric(label: '本月入校总人次', value: bundle.monthVisitors),
      _DisplayMetric(
        label: '今日入校总人数',
        value: bundle.todayIn,
        note: rate(bundle.todayInRate),
      ),
      _DisplayMetric(
        label: '今日出校总人数',
        value: bundle.todayOut,
        note: rate(bundle.todayOutRate),
      ),
      _DisplayMetric(
        label: '今日入校车辆总数',
        value: bundle.vehiclesIn,
        note: rate(bundle.vehiclesInRate),
      ),
      _DisplayMetric(
        label: '今日出校车辆总数',
        value: bundle.vehiclesOut,
        note: rate(bundle.vehiclesOutRate),
      ),
    ];
    return _MetricWrap(metrics: metrics);
  }
}

class _EmploymentBundle {
  const _EmploymentBundle({
    required this.overview,
    required this.postgraduate,
    required this.overseas,
  });

  final Map<String, dynamic> overview;
  final Map<String, dynamic> postgraduate;
  final Map<String, dynamic> overseas;
}

class _EmploymentContent extends StatefulWidget {
  const _EmploymentContent({required this.bundle});

  final _EmploymentBundle bundle;

  @override
  State<_EmploymentContent> createState() => _EmploymentContentState();
}

class _EmploymentContentState extends State<_EmploymentContent> {
  String? _year;

  List<Map<String, dynamic>> get _overviewRows =>
      asMapList(widget.bundle.overview['jsfbList1']);

  List<Map<String, dynamic>> get _postgraduateRows =>
      asMapList(widget.bundle.postgraduate['yxfbList1']);

  List<Map<String, dynamic>> get _overseasRows =>
      asMapList(widget.bundle.overseas['yxfbList1']);

  List<String> get _years {
    final values = <String>{};
    for (final row in asMapList(widget.bundle.overview['njxlList1'])) {
      final year = asString(row['year']).trim();
      if (year.isNotEmpty) values.add(year);
    }
    for (final list in [_overviewRows, _postgraduateRows, _overseasRows]) {
      for (final row in list) {
        final year = asString(row['year']).trim();
        if (year.isNotEmpty) values.add(year);
      }
    }
    final sorted = values.toList()..sort((a, b) => b.compareTo(a));
    return sorted;
  }

  @override
  void initState() {
    super.initState();
    _year = _defaultYear();
  }

  String? _defaultYear() {
    final years = _years;
    if (years.isEmpty) return null;
    for (final year in years) {
      final hasData = _overviewRows.any((row) => asString(row['year']) == year) ||
          _postgraduateRows.any((row) => asString(row['year']) == year) ||
          _overseasRows.any((row) => asString(row['year']) == year);
      if (hasData) return year;
    }
    return years.first;
  }

  List<Map<String, dynamic>> _forYear(
    List<Map<String, dynamic>> rows,
    String? year,
  ) {
    if (year == null) return rows;
    return rows.where((row) => asString(row['year']) == year).toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    final years = _years;
    final year = _year ?? _defaultYear();
    final overview = _forYear(_overviewRows, year);
    final postgraduate = _forYear(_postgraduateRows, year);
    final overseas = _forYear(_overseasRows, year);

    final overviewEntries = overview
        .map((row) => _DisplayEntry(
              label: asString(row['type_name'], fallback: '毕业去向'),
              value: asString(row['num']),
            ))
        .where((entry) => entry.value.isNotEmpty)
        .toList();

    final topGrouped = <String, int>{};
    for (final row in postgraduate) {
      final value = int.tryParse(asString(row['num'])) ?? 0;
      final doubleFirst = asString(row['sfsyl']) == '1';
      final label = doubleFirst ? '双一流高校' : '非双一流高校';
      topGrouped[label] = (topGrouped[label] ?? 0) + value;
    }
    final groupedEntries = topGrouped.entries
        .map((entry) => _DisplayEntry(
              label: entry.key,
              value: entry.value.toString(),
            ))
        .toList();
    final postgraduateUniversities = [...postgraduate]..sort((a, b) {
        final av = int.tryParse(asString(a['num'])) ?? 0;
        final bv = int.tryParse(asString(b['num'])) ?? 0;
        return bv.compareTo(av);
      });
    final postgraduateEntries = postgraduateUniversities
        .map((row) => _DisplayEntry(
              label:
                  '${asString(row['type_name'], fallback: '院校')}${asString(row['sfsyl']) == '1' ? ' · 双一流' : ''}',
              value: asString(row['num']),
            ))
        .where((entry) => entry.value.isNotEmpty)
        .toList();

    final overseasSorted = [...overseas]..sort((a, b) {
        final av = int.tryParse(asString(a['num'])) ?? 0;
        final bv = int.tryParse(asString(b['num'])) ?? 0;
        return bv.compareTo(av);
      });
    final overseasEntries = overseasSorted
        .map((row) => _DisplayEntry(
              label: asString(row['type_name'], fallback: '境外院校'),
              value: asString(row['num']),
            ))
        .where((entry) => entry.value.isNotEmpty)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (years.isNotEmpty) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final item in years)
                ChoiceChip(
                  label: Text(item),
                  selected: item == year,
                  onSelected: (_) => setState(() { _year = item; }),
                  showCheckmark: false,
                  labelStyle: TextStyle(
                    fontSize: 13,
                    fontWeight:
                        item == year ? FontWeight.w700 : FontWeight.w500,
                    color: item == year
                        ? palette.primary
                        : palette.textSecondary,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
        ],
        Text(
          '以下为接口返回的毕业去向统计，可按年份切换查看。',
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        _BarList(
          title: '毕业去向${year == null ? '' : '（$year 年）'}',
          entries: overviewEntries,
        ),
        const SizedBox(height: 18),
        _SubHeading('境内升学院校分布'),
        const SizedBox(height: 9),
        if (groupedEntries.isEmpty)
          Text('该年份暂无境内升学数据', style: theme.textTheme.bodySmall)
        else ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final entry in groupedEntries)
                StatusPill(
                  label: '${entry.label} ${entry.value} 人',
                  color: palette.primary,
                ),
            ],
          ),
          const SizedBox(height: 12),
          _BarList(title: '主要升学院校', entries: postgraduateEntries),
        ],
        const SizedBox(height: 18),
        _SubHeading('境外留学去向'),
        const SizedBox(height: 9),
        if (overseasEntries.isEmpty)
          Text('该年份暂无境外留学数据', style: theme.textTheme.bodySmall)
        else
          _BarList(title: '境外院校人数', entries: overseasEntries),
      ],
    );
  }
}

class _DisplayMetric {
  const _DisplayMetric({
    required this.label,
    required this.value,
    this.note = '',
  });

  final String label;
  final String value;
  final String note;
}

class _MetricWrap extends StatelessWidget {
  const _MetricWrap({required this.metrics});

  final List<_DisplayMetric> metrics;

  @override
  Widget build(BuildContext context) {
    if (metrics.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 10.0;
        final columns = constraints.maxWidth >= 520 ? 3 : 2;
        final width =
            (constraints.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final metric in metrics)
              SizedBox(
                width: width,
                child: _MetricTile(metric: metric),
              ),
          ],
        );
      },
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({required this.metric});

  final _DisplayMetric metric;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
      decoration: BoxDecoration(
        color: palette.surfaceAlt,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            metric.value.isEmpty ? '—' : metric.value,
            style: theme.textTheme.titleLarge?.copyWith(
              fontSize: 21,
              fontWeight: FontWeight.w800,
              color: palette.primaryDark,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            metric.label,
            style: theme.textTheme.bodySmall?.copyWith(
              fontSize: 12,
              height: 1.4,
            ),
          ),
          if (metric.note.isNotEmpty) ...[
            const SizedBox(height: 5),
            Text(
              metric.note,
              style: theme.textTheme.bodySmall?.copyWith(
                fontSize: 11.5,
                color: palette.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SubHeading extends StatelessWidget {
  const _SubHeading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: Theme.of(context).textTheme.titleSmall?.copyWith(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: Theme.of(context).colorScheme.onSurface,
          ),
    );
  }
}
