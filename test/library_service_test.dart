import 'package:blcu_one/services/library_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parses borrowing statistics from the library payload', () {
    final stats = LibraryBorrowStats.fromJson({
      'returnRequiredCount': 2,
      'canBorrowCount': '18',
      'appointmentCount': 1,
      'yearBorrowCount': 9,
      'yearSort': 34,
      'percent': 0.82,
      'warnDays': 3,
    });

    expect(stats.loanCount, 2);
    expect(stats.canBorrowCount, 18);
    expect(stats.appointmentCount, 1);
    expect(stats.yearBorrowCount, 9);
    expect(stats.yearSort, 34);
    expect(stats.percent, closeTo(0.82, 0.0001));
    expect(stats.warnDays, 3);
  });

  test('parses reservation rows and derives cancellation state', () {
    final begin = DateTime(2026, 12, 27, 10);
    final end = DateTime(2026, 12, 27, 11);
    final active = LibraryReservation.fromJson({
      'uuid': 'abc',
      'resvId': 12,
      'resvBeginTime': begin.millisecondsSinceEpoch,
      'resvEndTime': end.millisecondsSinceEpoch,
      'resvStatus': 1027,
      'memo': 'study',
      'resvDevInfoList': [
        {'labName': '图书馆', 'roomName': '三层A区', 'devName': '3A001'},
      ],
    });

    expect(active.location, '图书馆 · 三层A区 · 3A001');
    expect(active.begin, begin);
    expect(active.end, end);
    expect(active.cancelable, isTrue);
    expect(active.statusLabel, '待使用');

    final finished = LibraryReservation.fromJson({
      'uuid': 'def',
      'resvBeginTime': begin.millisecondsSinceEpoch,
      'resvEndTime': end.millisecondsSinceEpoch,
      'resvStatus': 1027 | 128,
    });
    expect(finished.finished, isTrue);
    expect(finished.cancelable, isFalse);
    expect(finished.statusLabel, '已结束');
  });
}
