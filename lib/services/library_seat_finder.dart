import 'library_layout.dart';
import 'library_service.dart';

enum AutoSeatPriority { tableEmpty, rowEmpty, taxiEmpty, sidesEmpty, other }

String autoSeatPriorityLabel(AutoSeatPriority priority) {
  switch (priority) {
    case AutoSeatPriority.tableEmpty:
      return '同桌均无人';
    case AutoSeatPriority.rowEmpty:
      return '同排均无人';
    case AutoSeatPriority.taxiEmpty:
      return '出租车距离 1 内无人';
    case AutoSeatPriority.sidesEmpty:
      return '两边无人';
    case AutoSeatPriority.other:
      return '其他可选';
  }
}

class AutoSeatMatch {
  const AutoSeatMatch({
    required this.area,
    required this.seat,
    required this.priority,
    required this.partial,
    required this.preferredStartMin,
    required this.preferredEndMin,
  });

  final LibrarySeatArea area;
  final LibrarySeat seat;
  final AutoSeatPriority priority;
  final bool partial;
  final int preferredStartMin;
  final int preferredEndMin;
}

class LibrarySeatFinder {
  LibrarySeatFinder(this.layout);

  final LibraryLayout layout;

  List<AutoSeatMatch> find({
    required List<LibrarySeatArea> areas,
    required Map<int, List<LibrarySeat>> seatsByArea,
    required DateTime date,
    required int filterStartMin,
    required int filterEndMin,
    required bool includePartial,
  }) {
    final fullIds = <int>{};
    for (final area in areas) {
      for (final seat in seatsByArea[area.id] ?? const <LibrarySeat>[]) {
        if (_isFullyAvailable(seat, date, filterStartMin, filterEndMin)) {
          fullIds.add(seat.devId);
        }
      }
    }

    final areaOrder = <int, int>{
      for (var i = 0; i < areas.length; i++) areas[i].id: i,
    };
    final matches = <AutoSeatMatch>[];
    for (final area in areas) {
      final areaLayout = layout.area(area.id);
      for (final seat in seatsByArea[area.id] ?? const <LibrarySeat>[]) {
        final full = fullIds.contains(seat.devId);
        var partial = false;
        var preferredStart = filterStartMin;
        var preferredEnd = filterEndMin;
        if (!full) {
          if (!includePartial) continue;
          final window = _bestPartialWindow(
            seat,
            date,
            filterStartMin,
            filterEndMin,
          );
          if (window == null) continue;
          partial = true;
          preferredStart = window.start;
          preferredEnd = window.end;
        }
        final relations = areaLayout?.seat(seat.devId);
        final priority = _priorityFor(relations, fullIds);
        matches.add(
          AutoSeatMatch(
            area: area,
            seat: seat,
            priority: priority,
            partial: partial,
            preferredStartMin: preferredStart,
            preferredEndMin: preferredEnd,
          ),
        );
      }
    }

    matches.sort((a, b) {
      if (a.partial != b.partial) return a.partial ? 1 : -1;
      final priority = a.priority.index.compareTo(b.priority.index);
      if (priority != 0) return priority;
      final areaCompare = (areaOrder[a.area.id] ?? 0)
          .compareTo(areaOrder[b.area.id] ?? 0);
      if (areaCompare != 0) return areaCompare;
      return a.seat.name.compareTo(b.seat.name);
    });
    return matches;
  }

  AutoSeatPriority _priorityFor(
    LibrarySeatRelations? relations,
    Set<int> fullIds,
  ) {
    if (relations == null) return AutoSeatPriority.other;
    if (relations.tableMembers.every(fullIds.contains)) {
      return AutoSeatPriority.tableEmpty;
    }
    if (relations.rowMembers.every(fullIds.contains)) {
      return AutoSeatPriority.rowEmpty;
    }
    if (relations.neighbors.every(fullIds.contains)) {
      return AutoSeatPriority.taxiEmpty;
    }
    if (relations.adjacent.every(fullIds.contains)) {
      return AutoSeatPriority.sidesEmpty;
    }
    return AutoSeatPriority.other;
  }

  bool _isFullyAvailable(
    LibrarySeat seat,
    DateTime date,
    int filterStart,
    int filterEnd,
  ) {
    if (!seat.available) return false;
    final openStart = parseSeatMinutes(seat.openStart) ?? 7 * 60;
    final openEnd = parseSeatMinutes(seat.openEnd) ?? 22 * 60 + 30;
    if (filterEnd <= filterStart ||
        filterStart < openStart ||
        filterEnd > openEnd) {
      return false;
    }
    final minDuration = seat.rule?.minResvTime ?? 60;
    final maxDuration = seat.rule?.maxResvTime ?? 930;
    final duration = filterEnd - filterStart;
    if (duration < minDuration || duration > maxDuration) return false;
    final busy = seatBusyRanges(seat, date, openStart, openEnd);
    return !rangesOverlapWindow(busy, filterStart, filterEnd);
  }

  ({int start, int end})? _bestPartialWindow(
    LibrarySeat seat,
    DateTime date,
    int filterStart,
    int filterEnd,
  ) {
    if (!seat.available) return null;
    final openStart = parseSeatMinutes(seat.openStart) ?? 7 * 60;
    final openEnd = parseSeatMinutes(seat.openEnd) ?? 22 * 60 + 30;
    final start = filterStart < openStart ? openStart : filterStart;
    final end = filterEnd > openEnd ? openEnd : filterEnd;
    if (end - start < (seat.rule?.minResvTime ?? 60)) return null;
    final minDuration = seat.rule?.minResvTime ?? 60;
    final maxDuration = seat.rule?.maxResvTime ?? 930;
    final busy = seatBusyRanges(seat, date, openStart, openEnd);
    final free = seatFreeRanges(busy, start, end);
    ({int start, int end})? best;
    for (final range in free) {
      final length = range.end - range.start;
      if (length < minDuration) continue;
      final clippedEnd = range.end - range.start > maxDuration
          ? range.start + maxDuration
          : range.end;
      final candidate = (start: range.start, end: clippedEnd);
      if (best == null ||
          candidate.end - candidate.start > best.end - best.start) {
        best = candidate;
      }
    }
    return best;
  }
}

int? parseSeatMinutes(String raw) {
  final match = RegExp(r'^(\d{1,2}):(\d{2})').firstMatch(raw.trim());
  if (match == null) return null;
  final hour = int.tryParse(match.group(1)!);
  final minute = int.tryParse(match.group(2)!);
  if (hour == null || minute == null) return null;
  return hour * 60 + minute;
}

List<({int start, int end})> seatBusyRanges(
  LibrarySeat seat,
  DateTime date,
  int openStart,
  int openEnd,
) {
  final dayStart = DateTime(date.year, date.month, date.day);
  final dayEnd = dayStart.add(const Duration(days: 1));
  final raw = <({int start, int end})>[];
  for (final busy in seat.busy) {
    final start = busy.start;
    final end = busy.end;
    if (start == null || end == null || !end.isAfter(start)) continue;
    final startMinute =
        start.isBefore(dayStart) ? 0 : start.difference(dayStart).inMinutes;
    final endMinute =
        end.isAfter(dayEnd) ? 24 * 60 : end.difference(dayStart).inMinutes;
    final clippedStart = startMinute < openStart ? openStart : startMinute;
    final clippedEnd = endMinute > openEnd ? openEnd : endMinute;
    if (clippedEnd > clippedStart) {
      raw.add((start: clippedStart, end: clippedEnd));
    }
  }
  raw.sort((a, b) => a.start.compareTo(b.start));
  final merged = <({int start, int end})>[];
  for (final range in raw) {
    if (merged.isEmpty || range.start > merged.last.end) {
      merged.add(range);
    } else if (range.end > merged.last.end) {
      merged[merged.length - 1] = (start: merged.last.start, end: range.end);
    }
  }
  return merged;
}

List<({int start, int end})> seatFreeRanges(
  List<({int start, int end})> busy,
  int openStart,
  int openEnd,
) {
  final result = <({int start, int end})>[];
  var cursor = openStart;
  for (final range in busy) {
    if (range.start > cursor) result.add((start: cursor, end: range.start));
    if (range.end > cursor) cursor = range.end;
  }
  if (cursor < openEnd) result.add((start: cursor, end: openEnd));
  return result;
}

bool rangesOverlapWindow(
  List<({int start, int end})> ranges,
  int start,
  int end,
) {
  for (final range in ranges) {
    if (start < range.end && end > range.start) return true;
  }
  return false;
}
