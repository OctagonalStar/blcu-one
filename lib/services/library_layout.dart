import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

class LibraryLayout {
  LibraryLayout(this.areas);

  final Map<int, LibraryAreaLayout> areas;

  static LibraryLayout? _cached;

  static Future<LibraryLayout> load() async {
    if (_cached != null) return _cached!;
    final raw = await rootBundle.loadString(
      'assets/library_maps/library_layout.json',
    );
    _cached = LibraryLayout.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    return _cached!;
  }

  factory LibraryLayout.fromJson(Map<String, dynamic> json) {
    final areasJson = json['areas'];
    final areas = <int, LibraryAreaLayout>{};
    if (areasJson is Map) {
      for (final entry in areasJson.entries) {
        final areaId = int.tryParse(entry.key.toString());
        if (areaId == null || entry.value is! Map) continue;
        areas[areaId] = LibraryAreaLayout.fromJson(
          areaId,
          Map<String, dynamic>.from(entry.value as Map),
        );
      }
    }
    return LibraryLayout(areas);
  }

  LibraryAreaLayout? area(int areaId) => areas[areaId];
}

class LibraryAreaLayout {
  LibraryAreaLayout({
    required this.areaId,
    required this.name,
    required this.floor,
    required this.imageAsset,
    required this.imageWidth,
    required this.imageHeight,
    required this.seats,
  });

  final int areaId;
  final String name;
  final String floor;
  final String imageAsset;
  final double imageWidth;
  final double imageHeight;
  final Map<int, LibrarySeatRelations> seats;

  double get aspectRatio =>
      imageWidth > 0 && imageHeight > 0 ? imageWidth / imageHeight : 1595 / 906;

  LibrarySeatRelations? seat(int devId) => seats[devId];

  factory LibraryAreaLayout.fromJson(int areaId, Map<String, dynamic> json) {
    final tablesJson = json['tables'] is Map
        ? Map<String, dynamic>.from(json['tables'] as Map)
        : <String, dynamic>{};
    final tableRows = <String, Map<String, List<int>>>{};
    for (final entry in tablesJson.entries) {
      final table = entry.value;
      if (table is! Map) continue;
      final rowsJson = table['rows'];
      if (rowsJson is! Map) continue;
      final rows = <String, List<int>>{};
      for (final rowEntry in rowsJson.entries) {
        final raw = rowEntry.value;
        if (raw is! List) continue;
        rows[rowEntry.key.toString()] = raw
            .map((item) => item is num ? item.toInt() : int.tryParse('$item'))
            .whereType<int>()
            .toList(growable: false);
      }
      tableRows[entry.key.toString()] = rows;
    }

    final seats = <int, LibrarySeatRelations>{};
    final seatsJson = json['seats'] is Map
        ? Map<String, dynamic>.from(json['seats'] as Map)
        : <String, dynamic>{};
    for (final entry in seatsJson.entries) {
      final devId = int.tryParse(entry.key);
      if (devId == null || entry.value is! Map) continue;
      final seat = Map<String, dynamic>.from(entry.value as Map);
      final tableId = seat['table']?.toString() ?? '';
      final rowId = seat['row']?.toString() ?? '';
      final index = seat['index'] is num
          ? (seat['index'] as num).toInt()
          : int.tryParse('${seat['index']}') ?? 0;
      final rows = tableRows[tableId] ?? const <String, List<int>>{};
      final rowMembers = rows[rowId] ?? const <int>[];
      final tableMembers = <int>[
        for (final row in rows.values) ...row,
      ];
      final adjacent = <int>[
        if (index > 0 && index - 1 < rowMembers.length) rowMembers[index - 1],
        if (index + 1 < rowMembers.length) rowMembers[index + 1],
      ];
      final facing = seat['facing'] is num
          ? (seat['facing'] as num).toInt()
          : int.tryParse('${seat['facing']}');
      final neighbors = <int>[...adjacent];
      if (facing != null) neighbors.add(facing);
      seats[devId] = LibrarySeatRelations(
        devId: devId,
        name: seat['name']?.toString() ?? '',
        tableId: tableId,
        rowId: rowId,
        index: index,
        tableMembers: tableMembers,
        rowMembers: rowMembers,
        adjacent: adjacent,
        facing: facing,
        neighbors: neighbors,
      );
    }

    return LibraryAreaLayout(
      areaId: areaId,
      name: json['name']?.toString() ?? '',
      floor: json['floor']?.toString() ?? '',
      imageAsset: json['image']?.toString() ??
          'assets/library_maps/$areaId.jpg',
      imageWidth: _doubleOf(json['imageWidth'], 1595),
      imageHeight: _doubleOf(json['imageHeight'], 906),
      seats: seats,
    );
  }
}

class LibrarySeatRelations {
  const LibrarySeatRelations({
    required this.devId,
    required this.name,
    required this.tableId,
    required this.rowId,
    required this.index,
    required this.tableMembers,
    required this.rowMembers,
    required this.adjacent,
    required this.facing,
    required this.neighbors,
  });

  final int devId;
  final String name;
  final String tableId;
  final String rowId;
  final int index;
  final List<int> tableMembers;
  final List<int> rowMembers;
  final List<int> adjacent;
  final int? facing;
  final List<int> neighbors;
}

double _doubleOf(dynamic value, double fallback) {
  if (value is num) return value.toDouble();
  return double.tryParse('$value') ?? fallback;
}
