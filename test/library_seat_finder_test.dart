import 'dart:io';

import 'package:blcu_one/services/library_layout.dart';
import 'package:blcu_one/services/library_seat_finder.dart';
import 'package:blcu_one/services/library_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('bundled layout dataset covers every seat and table relation', () async {
    final layout = await LibraryLayout.load();
    expect(layout.areas.length, 17);
    var seatCount = 0;
    for (final area in layout.areas.values) {
      expect(area.imageAsset, startsWith('assets/library_maps/'));
      expect(File(area.imageAsset).existsSync(), isTrue);
      expect(area.seats, isNotEmpty);
      for (final relation in area.seats.values) {
        seatCount += 1;
        expect(relation.tableMembers, contains(relation.devId));
        expect(relation.rowMembers, contains(relation.devId));
        expect(relation.neighbors, isNot(contains(relation.devId)));
        for (final adjacent in relation.adjacent) {
          expect(relation.rowMembers, contains(adjacent));
        }
        if (relation.facing != null) {
          final facing = area.seats[relation.facing]!;
          expect(facing.facing, relation.devId);
          expect(relation.tableMembers, contains(facing.devId));
        }
      }
    }
    expect(seatCount, 1044);
  });

  test('ranks seats by the four isolation priorities', () {
    final layout = _syntheticLayout();
    final date = DateTime(2026, 12, 27);
    final seats = _syntheticSeats(date);
    final area = LibrarySeatArea(
      id: 1,
      name: '测试区',
      floorName: '一层',
      rule: _rule,
      openStart: '07:00',
      openEnd: '22:30',
    );

    final matches = LibrarySeatFinder(layout).find(
      areas: [area],
      seatsByArea: {1: seats},
      date: date,
      filterStartMin: 8 * 60,
      filterEndMin: 12 * 60,
      includePartial: false,
    );
    final byId = {for (final match in matches) match.seat.devId: match};
    expect(byId[1]!.priority, AutoSeatPriority.tableEmpty);
    expect(byId[7]!.priority, AutoSeatPriority.rowEmpty);
    expect(byId[15]!.priority, AutoSeatPriority.taxiEmpty);
    expect(byId[21]!.priority, AutoSeatPriority.sidesEmpty);
    expect(byId[16]!.priority, AutoSeatPriority.other);
    expect(byId.containsKey(27), isFalse);
    expect(matches.first.seat.devId, 1);
    expect(matches.every((match) => !match.partial), isTrue);
  });

  test('includes partially available seats only when enabled', () {
    final layout = _syntheticLayout();
    final date = DateTime(2026, 12, 27);
    final seats = _syntheticSeats(date);
    final area = LibrarySeatArea(
      id: 1,
      name: '测试区',
      floorName: '一层',
      rule: _rule,
      openStart: '07:00',
      openEnd: '22:30',
    );
    final matches = LibrarySeatFinder(layout).find(
      areas: [area],
      seatsByArea: {1: seats},
      date: date,
      filterStartMin: 8 * 60,
      filterEndMin: 12 * 60,
      includePartial: true,
    );
    final partial = matches.firstWhere((match) => match.seat.devId == 27);
    expect(partial.partial, isTrue);
    expect(partial.preferredStartMin, 10 * 60);
    expect(partial.preferredEndMin, 12 * 60);
    expect(matches.last.partial, isTrue);
  });
}

const _rule = LibrarySeatRule(
  ruleId: 1,
  classKind: 8,
  minResvTime: 60,
  maxResvTime: 930,
  timeInterval: 5,
);

Map<String, dynamic> _seatEntry(
  int id, {
  required String table,
  required String row,
  required int index,
  int? facing,
}) {
  return {
    'name': 'S$id',
    'table': table,
    'row': row,
    'index': index,
    'facing': facing,
  };
}

LibraryLayout _syntheticLayout() {
  final seats = <String, dynamic>{};
  void addRow(String table, String row, List<int> ids, List<int?> facing) {
    for (var i = 0; i < ids.length; i++) {
      seats['${ids[i]}'] = _seatEntry(
        ids[i],
        table: table,
        row: row,
        index: i,
        facing: facing[i],
      );
    }
  }

  addRow('t1', '0', [1, 2, 3], [4, 5, 6]);
  addRow('t1', '1', [4, 5, 6], [1, 2, 3]);
  addRow('t2', '0', [7, 8, 9], [10, 11, 12]);
  addRow('t2', '1', [10, 11, 12], [7, 8, 9]);
  addRow('t3', '0', [15, 16, 17], [18, 19, 20]);
  addRow('t3', '1', [18, 19, 20], [15, 16, 17]);
  addRow('t4', '0', [21, 22, 23], [24, 25, 26]);
  addRow('t4', '1', [24, 25, 26], [21, 22, 23]);
  addRow('t5', '0', [27, 28], [null, null]);

  return LibraryLayout.fromJson({
    'areas': {
      '1': {
        'name': '测试区',
        'floor': '一层',
        'image': 'assets/library_maps/1.jpg',
        'imageWidth': 1595,
        'imageHeight': 906,
        'tables': {
          't1': {
            'rows': {
              '0': [1, 2, 3],
              '1': [4, 5, 6],
            },
          },
          't2': {
            'rows': {
              '0': [7, 8, 9],
              '1': [10, 11, 12],
            },
          },
          't3': {
            'rows': {
              '0': [15, 16, 17],
              '1': [18, 19, 20],
            },
          },
          't4': {
            'rows': {
              '0': [21, 22, 23],
              '1': [24, 25, 26],
            },
          },
          't5': {
            'rows': {
              '0': [27, 28],
            },
          },
        },
        'seats': seats,
      },
    },
  });
}

List<LibrarySeat> _syntheticSeats(DateTime date) {
  LibrarySeatBusy busyBetween(int startHour, int endHour) {
    return LibrarySeatBusy(
      start: DateTime(date.year, date.month, date.day, startHour),
      end: DateTime(date.year, date.month, date.day, endHour),
      status: 1027,
    );
  }

  final occupiedIds = {10, 17, 23, 24};
  final result = <LibrarySeat>[];
  for (var id = 1; id <= 28; id++) {
    if (id >= 13 && id <= 14) continue;
    final busy = <LibrarySeatBusy>[
      if (occupiedIds.contains(id)) busyBetween(8, 12),
      if (id == 27) busyBetween(8, 10),
    ];
    result.add(
      LibrarySeat(
        devId: id,
        name: 'S$id',
        roomName: '测试区',
        devStatus: 0,
        onlyView: false,
        rule: _rule,
        openStart: '07:00',
        openEnd: '22:30',
        busy: busy,
        xPercent: 1,
        yPercent: 1,
      ),
    );
  }
  return result;
}
