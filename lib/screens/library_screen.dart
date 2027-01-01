import 'package:material_ui/material_ui.dart';

import '../services/library_layout.dart';
import '../services/library_seat_finder.dart';
import '../services/library_service.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/common.dart';

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key, required this.state});

  final AppState state;

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  Future<LibraryBorrowStats>? _statsFuture;
  Future<List<LibraryReservation>>? _reservationsFuture;

  int _dayOffset = 0;
  List<LibrarySeatArea> _areas = const [];
  int? _selectedAreaId;
  List<LibrarySeat> _seats = const [];
  LibraryLayout? _layout;
  String? _layoutError;
  bool _areasLoading = true;
  bool _seatsLoading = false;
  bool _autoFinding = false;
  bool _includePartial = false;
  String? _areasError;
  String? _seatsError;
  int _areaRequest = 0;
  int _seatRequest = 0;
  int _filterStartMin = 8 * 60;
  int _filterEndMin = 22 * 60;

  LibraryService get _service => widget.state.library;

  DateTime get _selectedDate {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day).add(Duration(days: _dayOffset));
  }

  @override
  void initState() {
    super.initState();
    _statsFuture = _service.fetchBorrowStats();
    _reservationsFuture = _service.fetchReservations();
    _loadLayout();
    _loadAreas();
  }

  Future<void> _loadLayout() async {
    try {
      final layout = await LibraryLayout.load();
      if (!mounted) return;
      setState(() {
        _layout = layout;
        _layoutError = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _layoutError = displayError(error);
      });
    }
  }

  Future<void> _loadAreas() async {
    final request = ++_areaRequest;
    setState(() {
      _areasLoading = true;
      _areasError = null;
    });
    try {
      final areas = await _service.fetchSeatAreas(_selectedDate);
      if (!mounted || request != _areaRequest) return;
      var selected = _selectedAreaId;
      if (selected == null || !areas.any((area) => area.id == selected)) {
        selected = areas.isEmpty ? null : areas.first.id;
      }
      setState(() {
        _areas = areas;
        _selectedAreaId = selected;
        _areasLoading = false;
      });
      if (selected == null) {
        setState(() {
          _seats = const [];
          _seatsLoading = false;
          _seatsError = null;
        });
      } else {
        await _loadSeats(selected);
      }
    } catch (error) {
      if (!mounted || request != _areaRequest) return;
      setState(() {
        _areas = const [];
        _seats = const [];
        _areasError = displayError(error);
        _areasLoading = false;
        _seatsLoading = false;
      });
    }
  }

  Future<void> _loadSeats(int areaId) async {
    final request = ++_seatRequest;
    setState(() {
      _seatsLoading = true;
      _seatsError = null;
    });
    try {
      final seats = await _service.fetchSeats(areaId: areaId, date: _selectedDate);
      if (!mounted || request != _seatRequest) return;
      setState(() {
        _seats = seats;
        _seatsLoading = false;
      });
    } catch (error) {
      if (!mounted || request != _seatRequest) return;
      setState(() {
        _seats = const [];
        _seatsError = displayError(error);
        _seatsLoading = false;
      });
    }
  }

  void _reloadStats() {
    setState(() {
      _statsFuture = _service.fetchBorrowStats();
    });
  }

  void _reloadReservations() {
    setState(() {
      _reservationsFuture = _service.fetchReservations();
    });
  }

  Future<void> _refresh() async {
    final stats = _service.fetchBorrowStats();
    final reservations = _service.fetchReservations();
    setState(() {
      _statsFuture = stats;
      _reservationsFuture = reservations;
    });
    await Future.wait<void>([
      _swallow(stats),
      _swallow(reservations),
      _loadAreas(),
    ]);
  }

  void _changeDate(int offset) {
    if (_dayOffset == offset) return;
    setState(() {
      _dayOffset = offset;
    });
    _loadAreas();
  }

  void _selectArea(int? areaId) {
    if (areaId == null || areaId == _selectedAreaId) return;
    setState(() {
      _selectedAreaId = areaId;
    });
    _loadSeats(areaId);
  }

  LibrarySeatArea? get _selectedArea {
    for (final area in _areas) {
      if (area.id == _selectedAreaId) return area;
    }
    return null;
  }

  Future<void> _openReserveDialog(
    LibrarySeat seat, {
    LibrarySeatArea? area,
    int? preferredStartMin,
    int? preferredEndMin,
  }) async {
    if (!seat.available) {
      showAppSnack(context, '${seat.name} 当前不开放预约。');
      return;
    }
    final targetArea = area ?? _selectedArea;
    final rule = seat.rule ?? targetArea?.rule;
    if (rule == null) {
      showAppSnack(context, '当前座位缺少预约规则，暂时无法预约。');
      return;
    }
    final openStart = seat.openStart.isNotEmpty
        ? seat.openStart
        : (targetArea?.openStart ?? '07:00');
    final openEnd = seat.openEnd.isNotEmpty
        ? seat.openEnd
        : (targetArea?.openEnd ?? '22:30');
    final openStartMin = parseSeatMinutes(openStart) ?? 7 * 60;
    final openEndMin = parseSeatMinutes(openEnd) ?? 22 * 60 + 30;
    final minDuration = rule.minResvTime > 0 ? rule.minResvTime : 60;
    final busy = seatBusyRanges(seat, _selectedDate, openStartMin, openEndMin);
    final free = seatFreeRanges(busy, openStartMin, openEndMin);
    if (!free.any((range) => range.end - range.start >= minDuration)) {
      showAppSnack(context, '${seat.name} 当天已无可用时段。');
      return;
    }
    final created = await showDialog<bool>(
      context: context,
      builder: (context) => _ReserveDialog(
        service: _service,
        seat: seat,
        rule: rule,
        date: _selectedDate,
        openStart: openStart,
        openEnd: openEnd,
        preferredStartMin: preferredStartMin ?? _filterStartMin,
        preferredEndMin: preferredEndMin ?? _filterEndMin,
      ),
    );
    if (created == true && mounted) {
      showAppSnack(context, '预约成功');
      _reloadReservations();
      final areaId = _selectedAreaId;
      if (areaId != null) _loadSeats(areaId);
    }
  }

  Future<void> _autoFindSeats() async {
    if (_autoFinding) return;
    setState(() {
      _autoFinding = true;
    });
    try {
      final layout = _layout ?? await LibraryLayout.load();
      if (_layout == null && mounted) {
        setState(() {
          _layout = layout;
          _layoutError = null;
        });
      }
      final date = _selectedDate;
      final areas = _areas.isNotEmpty
          ? _areas
          : await _service.fetchSeatAreas(date);
      final entries = await Future.wait(
        areas.map((area) async {
          if (area.id == _selectedAreaId && _seats.isNotEmpty) {
            return MapEntry(area.id, _seats);
          }
          try {
            final seats = await _service.fetchSeats(
              areaId: area.id,
              date: date,
            );
            return MapEntry(area.id, seats);
          } catch (_) {
            return MapEntry(area.id, const <LibrarySeat>[]);
          }
        }),
      );
      final seatsByArea = Map<int, List<LibrarySeat>>.fromEntries(entries);
      final matches = LibrarySeatFinder(layout).find(
        areas: areas,
        seatsByArea: seatsByArea,
        date: date,
        filterStartMin: _filterStartMin,
        filterEndMin: _filterEndMin,
        includePartial: _includePartial,
      );
      if (!mounted) return;
      setState(() {
        _autoFinding = false;
      });
      if (matches.isEmpty) {
        showAppSnack(
          context,
          '未找到符合条件的座位，可尝试打开“包含部分可选”或调整时段。',
        );
        return;
      }
      final selected = await showDialog<AutoSeatMatch>(
        context: context,
        builder: (context) => _AutoFindDialog(
          matches: matches,
          date: date,
          filterStartMin: _filterStartMin,
          filterEndMin: _filterEndMin,
        ),
      );
      if (selected == null || !mounted) return;
      await _openReserveDialog(
        selected.seat,
        area: selected.area,
        preferredStartMin: selected.preferredStartMin,
        preferredEndMin: selected.preferredEndMin,
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _autoFinding = false;
      });
      showAppSnack(context, displayError(error));
    }
  }

  void _openReservationDetail(LibraryReservation reservation) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _ReservationDetailScreen(
          state: widget.state,
          reservation: reservation,
        ),
      ),
    );
  }

  Future<void> _cancelReservation(LibraryReservation reservation) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('取消预约'),
        content: Text(
          '确定取消 ${reservation.location.isEmpty ? '该座位' : reservation.location} '
          '${_formatDateRange(reservation.begin, reservation.end)} 的预约吗？',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('保留预约'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('取消预约'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await _service.cancelReservation(reservation.uuid);
      if (!mounted) return;
      showAppSnack(context, '已取消预约');
      _reloadReservations();
      final areaId = _selectedAreaId;
      if (areaId != null) _loadSeats(areaId);
    } catch (error) {
      if (!mounted) return;
      showAppSnack(context, displayError(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PageScrollView(
      onRefresh: _refresh,
      children: [
        const PageHeader(title: '图书馆'),
        _buildBorrowCard(theme),
        const SizedBox(height: 16),
        _buildReservationCard(theme),
        const SizedBox(height: 16),
        _buildMyReservationsCard(theme),
      ],
    );
  }

  Widget _buildBorrowCard(ThemeData theme) {
    final palette = context.palette;
    return SectionCard(
      title: '我的借阅',
      subtitle: '当前借阅、可借数量与年度借阅统计',
      trailing: IconButton(
        onPressed: _reloadStats,
        tooltip: '刷新借阅统计',
        icon: const Icon(Icons.refresh_rounded, size: 20),
      ),
      child: FutureBuilder<LibraryBorrowStats>(
        future: _statsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const LoadingView(message: '正在读取借阅统计…');
          }
          if (snapshot.hasError) {
            return ErrorStateView(
              title: '借阅统计加载失败',
              message: displayError(snapshot.error),
              onRetry: _reloadStats,
            );
          }
          final stats = snapshot.data;
          if (stats == null) {
            return const EmptyStateView(
              title: '暂无借阅统计',
              icon: Icons.menu_book_rounded,
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LayoutBuilder(
                builder: (context, constraints) {
                  final columns = constraints.maxWidth >= 620 ? 4 : 2;
                  const spacing = 12.0;
                  final itemWidth =
                      (constraints.maxWidth - spacing * (columns - 1)) / columns;
                  final tiles = [
                    _StatTile(
                      width: itemWidth,
                      icon: Icons.menu_book_rounded,
                      label: '当前借阅',
                      value: '${stats.loanCount}',
                      color: palette.primary,
                    ),
                    _StatTile(
                      width: itemWidth,
                      icon: Icons.library_add_check_rounded,
                      label: '可借数量',
                      value: '${stats.canBorrowCount}',
                      color: palette.success,
                    ),
                    _StatTile(
                      width: itemWidth,
                      icon: Icons.event_available_rounded,
                      label: '预约图书',
                      value: '${stats.appointmentCount}',
                      color: palette.warning,
                    ),
                    _StatTile(
                      width: itemWidth,
                      icon: Icons.auto_stories_rounded,
                      label: '年借阅量',
                      value: '${stats.yearBorrowCount}',
                      color: const Color(0xFF7A5C2E),
                    ),
                  ];
                  return Wrap(
                    spacing: spacing,
                    runSpacing: spacing,
                    children: tiles,
                  );
                },
              ),
              if (stats.percent > 0 || stats.yearSort > 0) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: palette.surfaceAlt,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: palette.border),
                  ),
                  child: Wrap(
                    spacing: 18,
                    runSpacing: 6,
                    children: [
                      if (stats.percent > 0)
                        _RankItem(
                          icon: Icons.trending_up_rounded,
                          text: '超过 ${(stats.percent * 100).round()}% 的读者',
                        ),
                      if (stats.yearSort > 0)
                        _RankItem(
                          icon: Icons.emoji_events_outlined,
                          text: '今年排名第 ${stats.yearSort} 位',
                        ),
                    ],
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _buildReservationCard(ThemeData theme) {
    final palette = context.palette;
    final startOptions = _timeOptions(7 * 60, 21 * 60);
    final endOptions = _timeOptions(_filterStartMin + 60, 22 * 60 + 30);
    return SectionCard(
      title: '座位预约',
      subtitle: '先选日期与查看时段，再在座位图上点击座位',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                '预约日期',
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: palette.textSecondary,
                ),
              ),
              ChoiceChip(
                label: const Text('今天'),
                selected: _dayOffset == 0,
                onSelected: (_) => _changeDate(0),
              ),
              ChoiceChip(
                label: const Text('明天'),
                selected: _dayOffset == 1,
                onSelected: (_) => _changeDate(1),
              ),
              Text(
                '${_selectedDate.month}月${_selectedDate.day}日 ${weekdayLabel(_selectedDate)}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: palette.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (_areasLoading && _areas.isEmpty)
            const LoadingView(message: '正在读取预约区域…')
          else if (_areasError != null)
            ErrorStateView(
              title: '预约区域加载失败',
              message: _areasError!,
              onRetry: _loadAreas,
            )
          else if (_areas.isEmpty)
            const EmptyStateView(
              title: '暂无可预约区域',
              message: '图书馆当前未开放该日期的座位预约。',
              icon: Icons.chair_outlined,
            )
          else ...[
            _areaSelector(theme),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _TimeDropdown(
                    label: '开始',
                    labelWidth: 36,
                    value: _filterStartMin,
                    options: startOptions,
                    enabled: !_seatsLoading,
                    onChanged: (minute) {
                      setState(() {
                        _filterStartMin = minute;
                        if (_filterEndMin < _filterStartMin + 60) {
                          _filterEndMin = _filterStartMin + 60;
                        }
                      });
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _TimeDropdown(
                    label: '结束',
                    labelWidth: 36,
                    value: _filterEndMin,
                    options: endOptions,
                    enabled: !_seatsLoading,
                    onChanged: (minute) {
                      setState(() {
                        _filterEndMin = minute;
                      });
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                FilledButton.icon(
                  onPressed: _seatsLoading || _autoFinding
                      ? null
                      : _autoFindSeats,
                  icon: _autoFinding
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.travel_explore_rounded, size: 18),
                  label: Text(_autoFinding ? '正在全楼查找…' : '智能找座'),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Switch(
                      value: _includePartial,
                      onChanged: _autoFinding
                          ? null
                          : (value) {
                              setState(() {
                                _includePartial = value;
                              });
                            },
                    ),
                    Text(
                      '包含部分可选',
                      style: theme.textTheme.bodySmall?.copyWith(fontSize: 12),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            _buildSeats(theme),
          ],
        ],
      ),
    );
  }

  Widget _areaSelector(ThemeData theme) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: palette.inputFill,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.border),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<int>(
          isExpanded: true,
          value: _selectedAreaId,
          borderRadius: BorderRadius.circular(12),
          items: [
            for (final area in _areas)
              DropdownMenuItem<int>(
                value: area.id,
                child: Text(
                  area.label,
                  style: theme.textTheme.bodyMedium,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: _selectArea,
        ),
      ),
    );
  }

  Widget _buildSeats(ThemeData theme) {
    final palette = context.palette;
    if (_seatsLoading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 28),
        child: LoadingView(message: '正在读取座位图…'),
      );
    }
    if (_seatsError != null) {
      return ErrorStateView(
        title: '座位图加载失败',
        message: _seatsError!,
        onRetry: () {
          final areaId = _selectedAreaId;
          if (areaId != null) _loadSeats(areaId);
        },
      );
    }
    if (_seats.isEmpty) {
      return const EmptyStateView(
        title: '该区域暂无座位数据',
        icon: Icons.chair_outlined,
      );
    }
    final areaId = _selectedAreaId;
    final areaLayout = areaId == null ? null : _layout?.area(areaId);
    if (_layout == null) {
      if (_layoutError != null) {
        return ErrorStateView(
          title: '座位图布局加载失败',
          message: _layoutError!,
          onRetry: _loadLayout,
        );
      }
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 28),
        child: LoadingView(message: '正在加载座位图布局…'),
      );
    }
    if (areaLayout == null) {
      return ErrorStateView(
        title: '缺少座位图资源',
        message: '当前区域未包含在本地座位图数据集中。',
        onRetry: _loadLayout,
      );
    }
    final area = _selectedArea;
    var freeCount = 0;
    var partialCount = 0;
    for (final seat in _seats) {
      final state = _seatSlotState(
        seat,
        _selectedDate,
        _filterStartMin,
        _filterEndMin,
      );
      if (state == _SeatSlotState.free) freeCount += 1;
      if (state == _SeatSlotState.partial) partialCount += 1;
    }
    final locatedSeats = _seats.where((seat) => seat.located).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 14,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              '${area?.name ?? '当前区域'} · 共 ${_seats.length} 个座位',
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w600,
                color: palette.textSecondary,
              ),
            ),
            Text(
              '该时段空闲 $freeCount · 部分已约 $partialCount',
              style: theme.textTheme.bodySmall?.copyWith(
                color: palette.textSecondary,
                fontSize: 12,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 12,
          runSpacing: 4,
          children: [
            _LegendDot(
              color: _seatSlotStateColor(_SeatSlotState.free),
              label: '空闲中',
            ),
            _LegendDot(
              color: _seatSlotStateColor(_SeatSlotState.partial),
              label: '部分已约',
            ),
            _LegendDot(
              color: _seatSlotStateColor(_SeatSlotState.busy),
              label: '已约满',
            ),
            _LegendDot(
              color: _seatSlotStateColor(_SeatSlotState.disabled),
              label: '不开放',
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (locatedSeats.isNotEmpty)
          _SeatMapView(
            areaLayout: areaLayout,
            seats: locatedSeats,
            date: _selectedDate,
            filterStartMin: _filterStartMin,
            filterEndMin: _filterEndMin,
            onSeatTap: (seat) => _openReserveDialog(seat),
          )
        else
          Text(
            '当前区域未返回座位图坐标，请刷新重试。',
            style: theme.textTheme.bodySmall?.copyWith(fontSize: 12),
          ),
      ],
    );
  }

  Widget _buildMyReservationsCard(ThemeData theme) {
    return SectionCard(
      title: '我的预约',
      trailing: IconButton(
        onPressed: _reloadReservations,
        tooltip: '刷新预约记录',
        icon: const Icon(Icons.refresh_rounded, size: 20),
      ),
      child: FutureBuilder<List<LibraryReservation>>(
        future: _reservationsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const LoadingView(message: '正在读取预约记录…');
          }
          if (snapshot.hasError) {
            return ErrorStateView(
              title: '预约记录加载失败',
              message: displayError(snapshot.error),
              onRetry: _reloadReservations,
            );
          }
          final reservations = snapshot.data ?? const <LibraryReservation>[];
          if (reservations.isEmpty) {
            return EmptyStateView(
              title: '暂无座位预约',
              message: '在上方选择空闲座位即可提交预约。',
              icon: Icons.event_seat_outlined,
            );
          }
          return Column(
            children: [
              for (var i = 0; i < reservations.length; i++) ...[
                _ReservationTile(
                  reservation: reservations[i],
                  onTap: () => _openReservationDetail(reservations[i]),
                  onCancel: reservations[i].cancelable
                      ? () => _cancelReservation(reservations[i])
                      : null,
                ),
                if (i != reservations.length - 1) const SizedBox(height: 10),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.width,
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  final double width;
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    return SizedBox(
      width: width,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: palette.surfaceAlt,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: palette.border),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, size: 20, color: color),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: palette.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      fontSize: 22,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RankItem extends StatelessWidget {
  const _RankItem({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 17, color: palette.primary),
        const SizedBox(width: 6),
        Text(
          text,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontSize: 13,
                color: palette.textPrimary,
              ),
        ),
      ],
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 11.5),
        ),
      ],
    );
  }
}

class _SeatMapView extends StatelessWidget {
  const _SeatMapView({
    required this.areaLayout,
    required this.seats,
    required this.date,
    required this.filterStartMin,
    required this.filterEndMin,
    this.onSeatTap,
    this.highlightDevId,
  });

  final LibraryAreaLayout areaLayout;
  final List<LibrarySeat> seats;
  final DateTime date;
  final int filterStartMin;
  final int filterEndMin;
  final ValueChanged<LibrarySeat>? onSeatTap;
  final int? highlightDevId;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return LayoutBuilder(
      builder: (context, constraints) {
        final mapWidth = constraints.maxWidth < 900
            ? 900.0
            : constraints.maxWidth;
        final mapHeight = mapWidth / areaLayout.aspectRatio;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: RepaintBoundary(
            child: Container(
              width: mapWidth,
              height: mapHeight,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: palette.border),
              ),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Image.asset(
                      areaLayout.imageAsset,
                      fit: BoxFit.fill,
                      errorBuilder: (context, error, stackTrace) => Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.map_outlined,
                              size: 40,
                              color: palette.textSecondary,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              '座位图资源加载失败，请重新打开页面。',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  for (final seat in seats)
                    if (seat.xPercent != null && seat.yPercent != null)
                      _positionedMarker(context, seat, mapWidth, mapHeight),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _positionedMarker(
    BuildContext context,
    LibrarySeat seat,
    double mapWidth,
    double mapHeight,
  ) {
    final palette = context.palette;
    final state = _seatSlotState(seat, date, filterStartMin, filterEndMin);
    final openStart = parseSeatMinutes(seat.openStart) ?? 7 * 60;
    final openEnd = parseSeatMinutes(seat.openEnd) ?? 22 * 60 + 30;
    final busy = seatBusyRanges(seat, date, openStart, openEnd);
    final busyText = busy.isEmpty
        ? '无占用时段'
        : '占用：${busy.map((r) => _formatMinuteRange(r.start, r.end)).join('、')}';
    final color = _seatSlotStateColor(state);
    final highlighted = highlightDevId != null && seat.devId == highlightDevId;
    final message = '${seat.name} · ${_seatSlotStateLabel(state)}\n$busyText';
    final markerSize = highlighted ? 24.0 : 16.0;
    final boxSize = highlighted ? 36.0 : 28.0;
    final marker = Container(
      width: markerSize,
      height: markerSize,
      decoration: BoxDecoration(
        color: highlighted
            ? palette.primary
            : state == _SeatSlotState.disabled
            ? color.withValues(alpha: 0.55)
            : color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: highlighted ? 3 : 2),
        boxShadow: highlighted
            ? [
                BoxShadow(
                  color: palette.primary.withValues(alpha: 0.45),
                  blurRadius: 10,
                  spreadRadius: 2,
                ),
              ]
            : null,
      ),
    );
    final interactive = onSeatTap == null
        ? marker
        : GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onSeatTap!(seat),
            child: marker,
          );
    return Positioned(
      left: seat.xPercent! / 100 * mapWidth - boxSize / 2,
      top: seat.yPercent! / 100 * mapHeight - boxSize / 2,
      width: boxSize,
      height: boxSize,
      child: Tooltip(
        message: message,
        child: Semantics(
          button: onSeatTap != null,
          label: message,
          child: Center(child: interactive),
        ),
      ),
    );
  }
}

class _ReservationTile extends StatelessWidget {
  const _ReservationTile({
    required this.reservation,
    this.onCancel,
    this.onTap,
  });

  final LibraryReservation reservation;
  final VoidCallback? onCancel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    final statusColor = reservation.finished
        ? palette.textSecondary
        : reservation.inUse
        ? palette.success
        : palette.primary;
    final meta = [
      if (reservation.testName.isNotEmpty) reservation.testName,
      if (reservation.memo.isNotEmpty) reservation.memo,
    ].join(' · ');
    final card = Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.surfaceAlt,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              Icons.event_seat_rounded,
              size: 20,
              color: statusColor,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        reservation.location.isEmpty
                            ? '图书馆座位'
                            : reservation.location,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (onTap != null)
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 20,
                        color: palette.textSecondary,
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  _formatDateRange(reservation.begin, reservation.end),
                  style: theme.textTheme.bodySmall?.copyWith(fontSize: 12.5),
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
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              StatusPill(label: reservation.statusLabel, color: statusColor),
              if (onCancel != null) ...[
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: onCancel,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(56, 32),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    visualDensity: VisualDensity.compact,
                  ),
                  child: const Text('取消预约'),
                ),
              ],
            ],
          ),
        ],
      ),
    );
    if (onTap == null) return card;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(13),
        onTap: onTap,
        child: card,
      ),
    );
  }
}

class _ReservationDetailScreen extends StatefulWidget {
  const _ReservationDetailScreen({
    required this.state,
    required this.reservation,
  });

  final AppState state;
  final LibraryReservation reservation;

  @override
  State<_ReservationDetailScreen> createState() =>
      _ReservationDetailScreenState();
}

class _ReservationDetailScreenState extends State<_ReservationDetailScreen> {
  Future<_ReservationSeatLocation>? _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_ReservationSeatLocation> _load() async {
    final reservation = widget.reservation;
    final layout = await LibraryLayout.load();
    final area = layout.area(reservation.roomId);
    List<LibrarySeat> seats = const [];
    if (reservation.roomId != 0) {
      final day = DateTime(
        reservation.begin.year,
        reservation.begin.month,
        reservation.begin.day,
      );
      seats = await widget.state.library.fetchSeats(
        areaId: reservation.roomId,
        date: day,
      );
    }
    LibrarySeat? target;
    for (final seat in seats) {
      if (seat.devId == reservation.devId ||
          (reservation.seatNumber.isNotEmpty &&
              seat.name == reservation.seatNumber)) {
        target = seat;
        break;
      }
    }
    return _ReservationSeatLocation(
      layout: layout,
      area: area,
      seats: seats,
      target: target,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final reservation = widget.reservation;
    final floor = reservation.floorName.trim();
    var areaName = reservation.areaName.trim();
    if (floor.isNotEmpty && areaName.startsWith(floor)) {
      areaName = areaName.substring(floor.length).trim();
    }
    return Scaffold(
      appBar: AppBar(title: const Text('预约详情')),
      body: PageScrollView(
        children: [
          SectionCard(
            title: '预约信息',
            child: Column(
              children: [
                _ReservationDetailRow(
                  label: '楼层',
                  value: floor.isEmpty ? '—' : floor,
                ),
                const Divider(height: 1),
                _ReservationDetailRow(
                  label: '分区',
                  value: areaName.isEmpty ? '—' : areaName,
                ),
                const Divider(height: 1),
                _ReservationDetailRow(
                  label: '号码',
                  value: reservation.seatNumber.isEmpty
                      ? '—'
                      : reservation.seatNumber,
                ),
                const Divider(height: 1),
                _ReservationDetailRow(
                  label: '时间',
                  value: _formatDateRange(reservation.begin, reservation.end),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SectionCard(
            title: '座位位置',
            child: FutureBuilder<_ReservationSeatLocation>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const LoadingView(message: '正在加载座位图…');
                }
                if (snapshot.hasError) {
                  return ErrorStateView(
                    title: '座位图加载失败',
                    message: displayError(snapshot.error),
                    onRetry: () => setState(() => _future = _load()),
                  );
                }
                final data = snapshot.data;
                if (data == null || data.area == null) {
                  return const EmptyStateView(
                    title: '暂无座位图信息',
                    icon: Icons.map_outlined,
                  );
                }
                final located = data.seats
                    .where((seat) => seat.located)
                    .toList();
                if (located.isEmpty) {
                  return Text(
                    '暂无座位图信息',
                    style: theme.textTheme.bodySmall,
                  );
                }
                final startMin =
                    reservation.begin.hour * 60 + reservation.begin.minute;
                var endMin =
                    reservation.end.hour * 60 + reservation.end.minute;
                if (endMin <= startMin) endMin = 24 * 60;
                final highlightId = data.target?.devId ??
                    (reservation.devId != 0 ? reservation.devId : null);
                return _SeatMapView(
                  areaLayout: data.area!,
                  seats: located,
                  date: reservation.begin,
                  filterStartMin: startMin,
                  filterEndMin: endMin,
                  highlightDevId: highlightId,
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ReservationSeatLocation {
  const _ReservationSeatLocation({
    required this.layout,
    required this.area,
    required this.seats,
    required this.target,
  });

  final LibraryLayout layout;
  final LibraryAreaLayout? area;
  final List<LibrarySeat> seats;
  final LibrarySeat? target;
}

class _ReservationDetailRow extends StatelessWidget {
  const _ReservationDetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 72,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                fontSize: 13,
                color: palette.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AutoFindDialog extends StatelessWidget {
  const _AutoFindDialog({
    required this.matches,
    required this.date,
    required this.filterStartMin,
    required this.filterEndMin,
  });

  final List<AutoSeatMatch> matches;
  final DateTime date;
  final int filterStartMin;
  final int filterEndMin;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    final full = matches.where((match) => !match.partial).toList();
    final partial = matches.where((match) => match.partial).toList();
    final fullCounts = <AutoSeatPriority, int>{
      for (final priority in AutoSeatPriority.values)
        priority: full.where((match) => match.priority == priority).length,
    };
    final countSummary = [
      for (final priority in AutoSeatPriority.values)
        if ((fullCounts[priority] ?? 0) > 0)
          '${autoSeatPriorityLabel(priority)} ${fullCounts[priority]}',
    ].join(' · ');
    final fullShown = full.take(40).toList();
    final partialShown = partial.take(20).toList();
    return AlertDialog(
      title: const Text('智能找座'),
      content: SizedBox(
        width: double.maxFinite,
        height: 400,
        child: ListView(
          shrinkWrap: true,
          children: [
            Text(
              '${date.month}月${date.day}日 ${weekdayLabel(date)} · '
              '${_formatMinuteRange(filterStartMin, filterEndMin)}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: palette.textSecondary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              countSummary.isEmpty ? '没有完整可用座位' : countSummary,
              style: theme.textTheme.bodySmall?.copyWith(fontSize: 12),
            ),
            if (fullShown.isNotEmpty) ...[
              const SizedBox(height: 10),
              _autoSectionTitle('完整可用座位（${full.length}）'),
              for (final match in fullShown)
                _autoMatchTile(context, match),
              if (full.length > fullShown.length)
                Padding(
                  padding: const EdgeInsets.only(top: 4, bottom: 8),
                  child: Text(
                    '仅展示优先级最高的前 ${fullShown.length} 个座位。',
                    style: theme.textTheme.bodySmall?.copyWith(fontSize: 12),
                  ),
                ),
            ],
            if (partialShown.isNotEmpty) ...[
              const SizedBox(height: 10),
              _autoSectionTitle('部分可选（${partial.length}，点击后按可约时段预约）'),
              for (final match in partialShown)
                _autoMatchTile(context, match),
              if (partial.length > partialShown.length)
                Padding(
                  padding: const EdgeInsets.only(top: 4, bottom: 8),
                  child: Text(
                    '仅展示前 ${partialShown.length} 个部分可选座位。',
                    style: theme.textTheme.bodySmall?.copyWith(fontSize: 12),
                  ),
                ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('关闭'),
        ),
      ],
    );
  }

  Widget _autoSectionTitle(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Builder(
        builder: (context) => Text(
          text,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: context.palette.textSecondary,
              ),
        ),
      ),
    );
  }

  Widget _autoMatchTile(BuildContext context, AutoSeatMatch match) {
    const priorityColors = [
      Color(0xFF1B9E77),
      Color(0xFF2F80D9),
      Color(0xFF7A5C2E),
      Color(0xFF5A6677),
      Color(0xFF9AA5B1),
    ];
    final color = priorityColors[match.priority.index];
    final partialText = match.partial
        ? ' · 可约 ${_formatMinuteRange(match.preferredStartMin, match.preferredEndMin)}'
        : '';
    return ListTile(
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 2),
      leading: CircleAvatar(
        radius: 14,
        backgroundColor: color.withValues(alpha: 0.14),
        child: Text(
          '${match.priority.index + 1}',
          style: TextStyle(
            color: color,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      title: Text(
        '${match.area.label} · ${match.seat.name}',
        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        '${autoSeatPriorityLabel(match.priority)}$partialText',
        style: const TextStyle(fontSize: 12),
      ),
      trailing: const Icon(Icons.chevron_right_rounded, size: 20),
      onTap: () => Navigator.of(context).pop(match),
    );
  }
}

class _ReserveDialog extends StatefulWidget {
  const _ReserveDialog({
    required this.service,
    required this.seat,
    required this.rule,
    required this.date,
    required this.openStart,
    required this.openEnd,
    required this.preferredStartMin,
    required this.preferredEndMin,
  });

  final LibraryService service;
  final LibrarySeat seat;
  final LibrarySeatRule rule;
  final DateTime date;
  final String openStart;
  final String openEnd;
  final int preferredStartMin;
  final int preferredEndMin;

  @override
  State<_ReserveDialog> createState() => _ReserveDialogState();
}

class _ReserveDialogState extends State<_ReserveDialog> {
  final _memoController = TextEditingController();
  late final int _openStartMin;
  late final int _openEndMin;
  late final List<({int start, int end})> _busyRanges;
  late int _startMin;
  late int _endMin;
  bool _submitting = false;
  String? _error;

  int get _minDuration =>
      widget.rule.minResvTime > 0 ? widget.rule.minResvTime : 60;
  int get _maxDuration =>
      widget.rule.maxResvTime > 0 ? widget.rule.maxResvTime : 930;

  @override
  void initState() {
    super.initState();
    _openStartMin = parseSeatMinutes(widget.openStart) ?? 7 * 60;
    final parsedEnd = parseSeatMinutes(widget.openEnd) ?? 22 * 60 + 30;
    _openEndMin = parsedEnd > _openStartMin ? parsedEnd : _openStartMin + 60;
    _busyRanges = seatBusyRanges(
      widget.seat,
      widget.date,
      _openStartMin,
      _openEndMin,
    );
    _pickInitialSlot();
  }

  void _pickInitialSlot() {
    final starts = _startOptions();
    final now = DateTime.now();
    final isToday = widget.date.year == now.year &&
        widget.date.month == now.month &&
        widget.date.day == now.day;
    final nowMin = now.hour * 60 + now.minute;
    final preferredStart = widget.preferredStartMin;
    final preferredEnd = widget.preferredEndMin;
    int? chosenStart;
    int? chosenEnd;
    if (starts.contains(preferredStart) &&
        _endOptionsFor(preferredStart).contains(preferredEnd) &&
        preferredEnd - preferredStart >= _minDuration &&
        preferredEnd - preferredStart <= _maxDuration &&
        !(isToday && preferredStart < nowMin) &&
        !_rangeOverlapsBusy(preferredStart, preferredEnd)) {
      chosenStart = preferredStart;
      chosenEnd = preferredEnd;
    }
    if (chosenStart == null) {
      final earliestToday = isToday ? ((nowMin + 29) ~/ 30) * 30 : _openStartMin;
      final ordered = <int>[
        for (final start in starts)
          if (start >= earliestToday) start,
        if (isToday)
          for (final start in starts)
            if (start < earliestToday) start,
      ];
      for (final start in ordered) {
        final end = start + _minDuration;
        if (end <= _openEndMin && !_rangeOverlapsBusy(start, end)) {
          chosenStart = start;
          chosenEnd = end;
          break;
        }
      }
    }
    if (chosenStart == null || chosenEnd == null) {
      final start = starts.isEmpty ? _openStartMin : starts.first;
      final ends = _endOptionsFor(start);
      chosenStart = start;
      chosenEnd = ends.isEmpty ? start + _minDuration : ends.first;
    }
    _startMin = chosenStart;
    _endMin = chosenEnd;
  }

  @override
  void dispose() {
    _memoController.dispose();
    super.dispose();
  }

  List<int> _startOptions() {
    final latestStart = _openEndMin - _minDuration;
    if (latestStart < _openStartMin) return const [];
    final result = <int>[];
    for (var minute = _openStartMin; minute <= latestStart; minute += 30) {
      result.add(minute);
    }
    return result;
  }

  List<int> _endOptionsFor(int start) {
    final minEnd = start + _minDuration;
    final maxEnd = (start + _maxDuration) < _openEndMin
        ? start + _maxDuration
        : _openEndMin;
    if (minEnd > maxEnd) return const [];
    final result = <int>[];
    for (var minute = minEnd; minute <= maxEnd; minute += 30) {
      result.add(minute);
    }
    if (result.isEmpty && minEnd <= maxEnd) result.add(minEnd);
    return result;
  }

  bool _rangeOverlapsBusy(int start, int end) {
    for (final range in _busyRanges) {
      if (start < range.end && end > range.start) return true;
    }
    return false;
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final begin = DateTime(
      widget.date.year,
      widget.date.month,
      widget.date.day,
      _startMin ~/ 60,
      _startMin % 60,
    );
    final end = DateTime(
      widget.date.year,
      widget.date.month,
      widget.date.day,
      _endMin ~/ 60,
      _endMin % 60,
    );
    final duration = _endMin - _startMin;
    if (_endMin > _openEndMin) {
      setState(() => _error = '结束时间不能超过开放时间。');
      return;
    }
    if (duration < _minDuration) {
      setState(() => _error = '预约时长不能少于 $_minDuration 分钟。');
      return;
    }
    if (duration > _maxDuration) {
      setState(() => _error = '预约时长不能超过 $_maxDuration 分钟。');
      return;
    }
    if (_rangeOverlapsBusy(_startMin, _endMin)) {
      setState(() => _error = '所选时段与已占用时段冲突，请参考上方占用时段调整。');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await widget.service.reserveSeat(
        devId: widget.seat.devId,
        rule: widget.rule,
        begin: begin,
        end: end,
        memo: _memoController.text,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = displayError(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    final startOptions = _startOptions();
    final endOptions = _endOptionsFor(_startMin);
    final selectedEnd = endOptions.contains(_endMin) || endOptions.isEmpty
        ? _endMin
        : endOptions.first;
    final freeRanges = seatFreeRanges(_busyRanges, _openStartMin, _openEndMin);
    return AlertDialog(
      title: Text('预约 ${widget.seat.name}'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${widget.date.year}-${twoDigits(widget.date.month)}-${twoDigits(widget.date.day)} '
                '${weekdayLabel(widget.date)}'
                '${widget.seat.roomName.isEmpty ? '' : ' · ${widget.seat.roomName}'}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: palette.textSecondary,
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: palette.surfaceAlt,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: palette.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '当日占用时段（${_formatMinutes(_openStartMin)}–${_formatMinutes(_openEndMin)} 开放）',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: palette.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    if (_busyRanges.isEmpty)
                      Text(
                        '暂无占用时段',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: palette.success,
                        ),
                      )
                    else
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final range in _busyRanges)
                            _TimeRangeTag(
                              label: _formatMinuteRange(range.start, range.end),
                              color: palette.danger,
                            ),
                        ],
                      ),
                    const SizedBox(height: 10),
                    Text(
                      '可预约空闲时段',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: palette.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    if (freeRanges.isEmpty)
                      Text(
                        '当日已约满',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: palette.danger,
                        ),
                      )
                    else
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final range in freeRanges)
                            _TimeRangeTag(
                              label: _formatMinuteRange(range.start, range.end),
                              color: palette.success,
                            ),
                        ],
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _TimeDropdown(
                label: '开始时间',
                value: _startMin,
                options: startOptions,
                enabled: !_submitting,
                onChanged: (minute) {
                  setState(() {
                    _startMin = minute;
                    final ends = _endOptionsFor(minute);
                    if (ends.isNotEmpty && !ends.contains(_endMin)) {
                      _endMin = ends.first;
                    }
                    _error = null;
                  });
                },
              ),
              const SizedBox(height: 10),
              _TimeDropdown(
                label: '结束时间',
                value: selectedEnd,
                options: endOptions,
                enabled: !_submitting,
                onChanged: (minute) {
                  setState(() {
                    _endMin = minute;
                    _error = null;
                  });
                },
              ),
              const SizedBox(height: 10),
              Text(
                '可预约时长 $_minDuration–$_maxDuration 分钟',
                style: theme.textTheme.bodySmall?.copyWith(fontSize: 12),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _memoController,
                enabled: !_submitting,
                maxLength: 40,
                decoration: const InputDecoration(
                  labelText: '备注（选填）',
                  counterText: '',
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(
                  _error!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: palette.danger,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.of(context).pop(false),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: _submitting ? null : _submit,
          child: _submitting
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('确认预约'),
        ),
      ],
    );
  }
}

class _TimeRangeTag extends StatelessWidget {
  const _TimeRangeTag({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _TimeDropdown extends StatelessWidget {
  const _TimeDropdown({
    required this.label,
    required this.value,
    required this.options,
    required this.enabled,
    required this.onChanged,
    this.labelWidth = 68,
  });

  final String label;
  final int value;
  final List<int> options;
  final bool enabled;
  final ValueChanged<int> onChanged;
  final double labelWidth;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: palette.inputFill,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        children: [
          SizedBox(
            width: labelWidth,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: palette.textSecondary,
                  ),
            ),
          ),
          Expanded(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<int>(
                isExpanded: true,
                value: options.contains(value) ? value : null,
                borderRadius: BorderRadius.circular(12),
                items: [
                  for (final minute in options)
                    DropdownMenuItem<int>(
                      value: minute,
                      child: Text(_formatMinutes(minute)),
                    ),
                ],
                onChanged: enabled
                    ? (minute) {
                        if (minute != null) onChanged(minute);
                      }
                    : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String _formatMinutes(int minutes) {
  return '${twoDigits(minutes ~/ 60)}:${twoDigits(minutes % 60)}';
}

String _formatDateRange(DateTime begin, DateTime end) {
  final sameDay =
      begin.year == end.year && begin.month == end.month && begin.day == end.day;
  final start = '${begin.month}月${begin.day}日 ${weekdayLabel(begin)} '
      '${twoDigits(begin.hour)}:${twoDigits(begin.minute)}';
  final finish = sameDay
      ? '${twoDigits(end.hour)}:${twoDigits(end.minute)}'
      : '${end.month}月${end.day}日 ${twoDigits(end.hour)}:${twoDigits(end.minute)}';
  return '$start – $finish';
}

List<int> _timeOptions(int from, int to) {
  if (to < from) return const [];
  final result = <int>[];
  for (var minute = from; minute <= to; minute += 30) {
    result.add(minute);
  }
  return result;
}

enum _SeatSlotState { free, partial, busy, disabled }

Color _seatSlotStateColor(_SeatSlotState state) {
  switch (state) {
    case _SeatSlotState.free:
      return const Color(0xFF1B9E77);
    case _SeatSlotState.partial:
      return const Color(0xFFD98218);
    case _SeatSlotState.busy:
      return const Color(0xFFD64545);
    case _SeatSlotState.disabled:
      return const Color(0xFF9AA5B1);
  }
}

String _seatSlotStateLabel(_SeatSlotState state) {
  switch (state) {
    case _SeatSlotState.free:
      return '空闲中';
    case _SeatSlotState.partial:
      return '部分已约';
    case _SeatSlotState.busy:
      return '已约满';
    case _SeatSlotState.disabled:
      return '不开放';
  }
}

_SeatSlotState _seatSlotState(
  LibrarySeat seat,
  DateTime date,
  int filterStart,
  int filterEnd,
) {
  if (!seat.available) return _SeatSlotState.disabled;
  final openStart = parseSeatMinutes(seat.openStart) ?? 7 * 60;
  final openEnd = parseSeatMinutes(seat.openEnd) ?? 22 * 60 + 30;
  final busy = seatBusyRanges(seat, date, openStart, openEnd);
  final minDuration = seat.rule?.minResvTime ?? 60;
  final free = seatFreeRanges(busy, openStart, openEnd);
  if (!free.any((range) => range.end - range.start >= minDuration)) {
    return _SeatSlotState.busy;
  }
  final overlap = busy
      .where((range) => filterStart < range.end && filterEnd > range.start)
      .toList();
  if (overlap.isEmpty) return _SeatSlotState.free;
  final coversAll = overlap.length == 1 &&
      overlap.first.start <= filterStart &&
      overlap.first.end >= filterEnd;
  return coversAll ? _SeatSlotState.busy : _SeatSlotState.partial;
}

String _formatMinuteRange(int start, int end) {
  return '${_formatMinutes(start)}–${_formatMinutes(end)}';
}

Future<void> _swallow<T>(Future<T> future) async {
  try {
    await future;
  } catch (_) {
    // The section's own FutureBuilder renders the failure state.
  }
}
