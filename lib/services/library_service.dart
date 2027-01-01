import 'dart:async';

import '../utils/formatters.dart';
import 'auth_service.dart';
import 'net_client.dart';

class LibraryException implements Exception {
  LibraryException(this.message, {this.authExpired = false});

  final String message;
  final bool authExpired;

  @override
  String toString() => message;
}

class LibraryBorrowStats {
  const LibraryBorrowStats({
    required this.loanCount,
    required this.canBorrowCount,
    required this.appointmentCount,
    required this.yearBorrowCount,
    required this.yearSort,
    required this.percent,
    required this.warnDays,
  });

  final int loanCount;
  final int canBorrowCount;
  final int appointmentCount;
  final int yearBorrowCount;
  final int yearSort;
  final double percent;
  final int warnDays;

  factory LibraryBorrowStats.fromJson(Map<String, dynamic> json) {
    return LibraryBorrowStats(
      loanCount: asInt(json['returnRequiredCount']),
      canBorrowCount: asInt(json['canBorrowCount']),
      appointmentCount: asInt(json['appointmentCount']),
      yearBorrowCount: asInt(json['yearBorrowCount']),
      yearSort: asInt(json['yearSort']),
      percent: _doubleOf(json['percent']),
      warnDays: asInt(json['warnDays'], fallback: 3),
    );
  }
}

class LibrarySeatRule {
  const LibrarySeatRule({
    required this.ruleId,
    required this.classKind,
    required this.minResvTime,
    required this.maxResvTime,
    required this.timeInterval,
  });

  final int ruleId;
  final int classKind;
  final int minResvTime;
  final int maxResvTime;
  final int timeInterval;

  factory LibrarySeatRule.fromJson(Map<String, dynamic> json) {
    return LibrarySeatRule(
      ruleId: asInt(json['ruleId']),
      classKind: asInt(json['classKind'], fallback: 8),
      minResvTime: asInt(json['minResvTime'], fallback: 60),
      maxResvTime: asInt(json['maxResvTime'], fallback: 930),
      timeInterval: asInt(json['timeInterval'], fallback: 5),
    );
  }
}

class LibrarySeatArea {
  const LibrarySeatArea({
    required this.id,
    required this.name,
    required this.floorName,
    required this.rule,
    required this.openStart,
    required this.openEnd,
  });

  final int id;
  final String name;
  final String floorName;
  final LibrarySeatRule? rule;
  final String openStart;
  final String openEnd;

  String get label => floorName.isEmpty || name.startsWith(floorName)
      ? name
      : '$floorName · $name';
}

class LibrarySeatBusy {
  const LibrarySeatBusy({required this.start, required this.end, required this.status});

  final DateTime? start;
  final DateTime? end;
  final int status;
}

class LibrarySeat {
  const LibrarySeat({
    required this.devId,
    required this.name,
    required this.roomName,
    required this.devStatus,
    required this.onlyView,
    required this.rule,
    required this.openStart,
    required this.openEnd,
    required this.busy,
    this.xPercent,
    this.yPercent,
  });

  final int devId;
  final String name;
  final String roomName;
  final int devStatus;
  final bool onlyView;
  final LibrarySeatRule? rule;
  final String openStart;
  final String openEnd;
  final List<LibrarySeatBusy> busy;
  final double? xPercent;
  final double? yPercent;

  bool get available => !onlyView && devStatus == 0;
  bool get located => xPercent != null && yPercent != null;
}

class LibraryReservation {
  const LibraryReservation({
    required this.uuid,
    required this.resvId,
    required this.begin,
    required this.end,
    required this.status,
    required this.testName,
    required this.memo,
    required this.location,
    this.floorName = '',
    this.areaName = '',
    this.seatNumber = '',
    this.devId = 0,
    this.roomId = 0,
  });

  final String uuid;
  final int resvId;
  final DateTime begin;
  final DateTime end;
  final int status;
  final String testName;
  final String memo;
  final String location;
  final String floorName;
  final String areaName;
  final String seatNumber;
  final int devId;
  final int roomId;

  bool get finished => (status & 128) != 0;
  bool get cancelable => !finished && (status & 4) == 0;
  bool get inUse => !finished && (status & 4) != 0;

  String get statusLabel {
    if (finished) return '已结束';
    if (inUse) return '使用中';
    return '待使用';
  }

  factory LibraryReservation.fromJson(Map<String, dynamic> json) {
    final devices = json['resvDevInfoList'];
    var location = '';
    var floorName = '';
    var areaName = '';
    var seatNumber = '';
    var devId = 0;
    var roomId = 0;
    if (devices is List && devices.isNotEmpty && devices.first is Map) {
      final device = Map<String, dynamic>.from(devices.first as Map);
      floorName = asString(device['labName']).trim();
      areaName = asString(device['roomName']).trim();
      seatNumber = asString(device['devName']).trim();
      devId = asInt(device['devId']);
      roomId = asInt(device['roomId']);
      location = [
        floorName,
        areaName,
        seatNumber,
      ].where((part) => part.isNotEmpty).join(' · ');
    }
    return LibraryReservation(
      uuid: asString(json['uuid']),
      resvId: asInt(json['resvId']),
      begin: _dateTimeFromEpoch(json['resvBeginTime']),
      end: _dateTimeFromEpoch(json['resvEndTime']),
      status: asInt(json['resvStatus']),
      testName: asString(json['testName']).trim(),
      memo: asString(json['memo']).trim(),
      location: location,
      floorName: floorName,
      areaName: areaName,
      seatNumber: seatNumber,
      devId: devId,
      roomId: roomId,
    );
  }
}

class LibraryService {
  LibraryService({required this.net});

  final NetClient net;

  static const String _libOrigin = 'https://lib.blcu.edu.cn';
  static const String _libWebUrl = '$_libOrigin/scenemanage/web_library';
  static const String _kjyyOrigin = 'https://libkjyy.blcu.edu.cn';
  static const String _kjyyApi = '$_kjyyOrigin/ic-web';

  String? _libToken;
  _KjyySession? _kjyySession;

  Future<LibraryBorrowStats> fetchBorrowStats() async {
    final data = await _libGet(
      '/opac/api/scene-required/map-for-scene-required-display',
    );
    return LibraryBorrowStats.fromJson(data);
  }

  Future<List<LibrarySeatArea>> fetchSeatAreas(DateTime date) async {
    final data = await _kjyyGet(
      '/reserve/seatArea',
      query: {'date': _compactDate(date)},
    );
    final floors = data['data'];
    final areas = <LibrarySeatArea>[];
    if (floors is! List) return areas;

    for (final floor in floors) {
      if (floor is! Map) continue;
      final floorMap = Map<String, dynamic>.from(floor);
      final floorName = asString(floorMap['name']).trim();
      final children = floorMap['children'];
      if (children is! List) continue;
      for (final child in children) {
        _collectSeatArea(child, floorName, areas);
      }
    }
    areas.sort((a, b) {
      final floorCompare = _floorRank(a.floorName).compareTo(
        _floorRank(b.floorName),
      );
      if (floorCompare != 0) return floorCompare;
      final nameCompare = a.name.compareTo(b.name);
      if (nameCompare != 0) return nameCompare;
      return a.id.compareTo(b.id);
    });
    return areas;
  }

  static const _floorNumerals = {
    '一': 1,
    '二': 2,
    '三': 3,
    '四': 4,
    '五': 5,
    '六': 6,
    '七': 7,
    '八': 8,
    '九': 9,
    '十': 10,
  };

  static int _floorRank(String floorName) {
    final digits = RegExp(r'\d+').firstMatch(floorName)?.group(0);
    if (digits != null) return int.parse(digits);
    final chinese = RegExp(
      r'[一二三四五六七八九十]+',
    ).firstMatch(floorName)?.group(0);
    if (chinese == null) return 99;
    if (chinese == '十') return 10;
    if (chinese.length == 1) return _floorNumerals[chinese] ?? 99;
    if (chinese.startsWith('十')) {
      return 10 + (_floorNumerals[chinese.substring(1)] ?? 0);
    }
    if (chinese.endsWith('十')) {
      return (_floorNumerals[chinese.substring(0, 1)] ?? 1) * 10;
    }
    return _floorNumerals[chinese] ?? 99;
  }

  Future<List<LibrarySeat>> fetchSeats({
    required int areaId,
    required DateTime date,
  }) async {
    final data = await _kjyyGet(
      '/reserve',
      query: {
        'roomIds': '$areaId',
        'resvDates': _compactDate(date),
        'sysKind': '8',
      },
    );
    final seats = data['data'];
    if (seats is! List) return const [];

    final result = <LibrarySeat>[];
    for (final seat in seats) {
      if (seat is! Map) continue;
      final map = Map<String, dynamic>.from(seat);
      final devId = asInt(map['devId']);
      if (devId == 0) continue;
      final ruleMap = map['resvRule'];
      final rule =
          ruleMap is Map ? LibrarySeatRule.fromJson(Map<String, dynamic>.from(ruleMap)) : null;
      final busy = <LibrarySeatBusy>[];
      final rawBusy = map['resvInfo'];
      if (rawBusy is List) {
        for (final item in rawBusy) {
          if (item is! Map) continue;
          final busyMap = Map<String, dynamic>.from(item);
          final status = asInt(busyMap['resvStatus']);
          if ((status & 128) != 0) continue;
          final start = _dateTimeOrNull(
            busyMap['startTime'] ?? busyMap['resvBeginTime'],
          );
          final end = _dateTimeOrNull(
            busyMap['endTime'] ?? busyMap['resvEndTime'],
          );
          busy.add(LibrarySeatBusy(start: start, end: end, status: status));
        }
      }
      final coordinate = _parseCoordinate(map['coordinate']);
      result.add(
        LibrarySeat(
          devId: devId,
          name: asString(map['devName']).trim(),
          roomName: asString(map['roomName']).trim(),
          devStatus: asInt(map['devStatus']),
          onlyView: map['onlyView'] == true,
          rule: rule,
          openStart: asString(map['openStart'], fallback: '07:00'),
          openEnd: asString(map['openEnd'], fallback: '22:30'),
          busy: busy,
          xPercent: coordinate.$1,
          yPercent: coordinate.$2,
        ),
      );
    }
    result.sort((a, b) => a.name.compareTo(b.name));
    return result;
  }

  Future<void> reserveSeat({
    required int devId,
    required LibrarySeatRule rule,
    required DateTime begin,
    required DateTime end,
    String memo = '',
  }) async {
    final beginText = _apiDateTime(begin);
    await _kjyyGet(
      '/device/tips',
      query: {
        'devId': '$devId',
        'classKind': '${rule.classKind}',
        'resvRuleId': '${rule.ruleId}',
        'chooseBeginTime': beginText,
        'isConsole': 'false',
      },
    );
    final session = await _ensureKjyySession();
    await _kjyyRequest(
      'POST',
      '/reserve',
      body: {
        'sysKind': rule.classKind,
        'appAccNo': session.accNo,
        'memberKind': 1,
        'resvMember': [session.accNo],
        'resvBeginTime': beginText,
        'resvEndTime': _apiDateTime(end),
        'testName': '',
        'captcha': '',
        'resvProperty': 32,
        'resvDev': [devId],
        'memo': memo.trim(),
      },
    );
  }

  Future<List<LibraryReservation>> fetchReservations() async {
    final now = DateTime.now();
    final data = await _kjyyGet(
      '/reserve/resvInfo',
      query: {
        'beginDate': formatIsoDate(now),
        'endDate': formatIsoDate(now.add(const Duration(days: 14))),
        'needStatus': '65535',
        'page': '1',
        'pageNum': '50',
        'orderKey': 'gmt_create',
        'orderModel': 'desc',
      },
    );
    final rows = data['data'];
    if (rows is! List) return const [];
    final result = <LibraryReservation>[];
    for (final row in rows) {
      if (row is! Map) continue;
      final reservation = LibraryReservation.fromJson(Map<String, dynamic>.from(row));
      if (reservation.uuid.isEmpty) continue;
      if (reservation.end.isAfter(now)) result.add(reservation);
    }
    result.sort((a, b) => a.begin.compareTo(b.begin));
    return result;
  }

  Future<void> cancelReservation(String uuid) async {
    await _kjyyRequest('POST', '/reserve/delete', body: {'uuid': uuid});
  }

  void _collectSeatArea(
    dynamic node,
    String floorName,
    List<LibrarySeatArea> output,
  ) {
    if (node is! Map) return;
    final map = Map<String, dynamic>.from(node);
    final name = asString(map['name']).trim();
    final children = map['children'];
    if (children is List && children.isNotEmpty) {
      for (final child in children) {
        _collectSeatArea(child, floorName.isEmpty ? name : floorName, output);
      }
      return;
    }
    final id = asInt(map['id']);
    if (id == 0) return;
    final ruleMap = map['resvRule'];
    final openTimesMap = map['openTimes'];
    var openStart = '';
    var openEnd = '';
    if (openTimesMap is Map) {
      openStart = asString(openTimesMap['openStart']);
      openEnd = asString(openTimesMap['openEnd']);
    }
    output.add(
      LibrarySeatArea(
        id: id,
        name: name.isEmpty ? '预约区域' : name,
        floorName: floorName,
        rule: ruleMap is Map
            ? LibrarySeatRule.fromJson(Map<String, dynamic>.from(ruleMap))
            : null,
        openStart: openStart.isEmpty ? '07:00' : openStart,
        openEnd: openEnd.isEmpty ? '22:30' : openEnd,
      ),
    );
  }

  Future<Map<String, dynamic>> _libGet(
    String path, {
    Map<String, String>? query,
  }) async {
    for (var attempt = 0; attempt < 2; attempt++) {
      final token = await _ensureLibToken(force: attempt > 0);
      final uri = Uri.https('lib.blcu.edu.cn', '/gateway$path', query);
      final response = await net.get(
        uri.toString(),
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
        },
      );
      if (response.statusCode == 401 || response.statusCode == 403) {
        _libToken = null;
        if (attempt == 0) continue;
        throw LibraryException('图书馆会话已失效，请重新登录。', authExpired: true);
      }
      final body = response.jsonValue();
      if (body is! Map) {
        throw LibraryException('图书馆接口返回异常（${response.statusCode}）。');
      }
      final map = Map<String, dynamic>.from(body);
      final status = asInt(map['statusCode']);
      if (status == 401 || status == 403 || status == 498) {
        _libToken = null;
        if (attempt == 0) continue;
        throw LibraryException('图书馆会话已失效，请重新登录。', authExpired: true);
      }
      if (status != 200) {
        throw LibraryException(
          _errorMessage(map) ?? '图书馆接口请求失败（$status）。',
        );
      }
      final data = map['data'];
      return data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};
    }
    throw LibraryException('图书馆会话已失效，请重新登录。', authExpired: true);
  }

  Future<String> _fetchOrgToken() async {
    try {
      final response = await net.post(
        '$_libOrigin/jwt/api/Auth/AccessToken',
        json: {'orgCode': 'blcu'},
        headers: {'Accept': 'application/json'},
      );
      if (response.statusCode == 200) {
        final body = response.jsonValue();
        final data = body is Map ? body['data'] : null;
        final token = data is Map ? asString(data['token']).trim() : '';
        if (token.isNotEmpty) return token;
      }
    } catch (_) {
      // The endpoint is optional; the web client falls back to the org code.
    }
    return 'blcu';
  }

  Future<String> _ensureLibToken({bool force = false}) async {
    if (!force && _libToken != null) return _libToken!;
    _libToken = null;

    final orgToken = await _fetchOrgToken();

    final libCasLogin = Uri(
      scheme: 'https',
      host: 'lib.blcu.edu.cn',
      path: '/cas/cas/login',
      queryParameters: {
        'service': _libWebUrl,
        'orgcode': 'blcu',
      },
    ).toString();
    final authUri = Uri(
      scheme: 'https',
      host: 'authserver.blcu.edu.cn',
      path: '/authserver/login',
      queryParameters: {
        'service': '$libCasLogin&oauth_provider=thirdProvider',
      },
    );
    final casResponse = await net.get(
      authUri.toString(),
      headers: {'Referer': '${AuthService.authOrigin}/'},
    );
    if (casResponse.url.contains('authserver.blcu.edu.cn') &&
        casResponse.text().contains('pwdFromId')) {
      throw LibraryException('统一身份认证会话已失效，请重新登录。', authExpired: true);
    }
    final ticket = Uri.tryParse(casResponse.url)?.queryParameters['ticket'] ?? '';
    if (ticket.isEmpty) {
      throw LibraryException('图书馆单点登录未返回有效票据，请稍后重试。');
    }

    final exchangeUri = Uri.https(
      'lib.blcu.edu.cn',
      '/gateway/useridentify/web/api/third-part-auth/token-by-cas-for-verify-first-login',
      {'ticket': ticket, 'service': _libWebUrl, 'type': '1'},
    );
    final exchangeResponse = await net.get(
      exchangeUri.toString(),
      headers: {
        'Authorization': 'Bearer $orgToken',
        'Accept': 'application/json',
      },
    );
    final exchangeBody = exchangeResponse.jsonValue();
    if (exchangeBody is! Map) {
      throw LibraryException('图书馆登录凭证解析失败，请稍后重试。');
    }
    final exchangeMap = Map<String, dynamic>.from(exchangeBody);
    final status = asInt(exchangeMap['statusCode']);
    if (status != 200) {
      throw LibraryException(
        _errorMessage(exchangeMap) ??
            (status == 498
                ? '图书馆登录票据已失效，请重新登录。'
                : '图书馆登录失败（$status）。'),
        authExpired: status == 498,
      );
    }
    final exchangeData = exchangeMap['data'];
    final userToken =
        exchangeData is Map ? asString(exchangeData['token']) : '';
    if (userToken.isEmpty) {
      throw LibraryException('图书馆登录未返回用户令牌，请稍后重试。');
    }
    _libToken = userToken;
    return userToken;
  }

  Future<Map<String, dynamic>> _kjyyGet(
    String path, {
    Map<String, String>? query,
  }) {
    return _kjyyRequest('GET', path, query: query);
  }

  Future<Map<String, dynamic>> _kjyyRequest(
    String method,
    String path, {
    Map<String, String>? query,
    Map<String, dynamic>? body,
  }) async {
    for (var attempt = 0; attempt < 2; attempt++) {
      final session = await _ensureKjyySession(force: attempt > 0);
      final uri = Uri.https('libkjyy.blcu.edu.cn', '/ic-web$path', query);
      final headers = <String, String>{
        'token': session.token,
        'lan': '1',
        'Accept': 'application/json',
        'Referer': '$_kjyyOrigin/',
      };
      final response = method == 'POST'
          ? await net.post(uri.toString(), headers: headers, json: body ?? const {})
          : await net.get(uri.toString(), headers: headers);
      if (response.statusCode == 401 || response.statusCode == 403) {
        _kjyySession = null;
        if (attempt == 0) continue;
        throw LibraryException('图书馆预约系统会话已失效，请重新登录。', authExpired: true);
      }
      final parsed = response.jsonValue();
      if (parsed is! Map) {
        throw LibraryException('图书馆预约接口返回异常（${response.statusCode}）。');
      }
      final map = Map<String, dynamic>.from(parsed);
      final code = asInt(map['code'], fallback: -1);
      if (code == 300) {
        _kjyySession = null;
        if (attempt == 0) continue;
        throw LibraryException('图书馆预约系统会话已失效，请重新登录。', authExpired: true);
      }
      if (code != 0) {
        throw LibraryException(
          asString(map['message'], fallback: '图书馆预约接口请求失败（$code）。'),
        );
      }
      return map;
    }
    throw LibraryException('图书馆预约系统会话已失效，请重新登录。', authExpired: true);
  }

  Future<_KjyySession> _ensureKjyySession({bool force = false}) async {
    if (!force && _kjyySession != null) return _kjyySession!;
    if (!force) {
      final current = await _fetchKjyyUserInfo();
      if (current != null) {
        _kjyySession = current;
        return current;
      }
    }

    final addressUri = Uri.https(
      'libkjyy.blcu.edu.cn',
      '/ic-web/auth/address',
      {
        'finalAddress': '$_kjyyOrigin/',
        'manager': 'false',
        'consoleType': '16',
      },
    );
    final addressResponse = await net.get(
      addressUri.toString(),
      headers: {'Accept': 'application/json', 'Referer': '$_kjyyOrigin/'},
    );
    final addressBody = addressResponse.jsonValue();
    final addressData = addressBody is Map ? addressBody['data'] : null;
    final loginUrl = asString(addressData);
    if (loginUrl.isEmpty) {
      throw LibraryException('无法获取图书馆预约系统登录地址，请稍后重试。');
    }
    final loginResponse = await net.get(
      loginUrl,
      headers: {'Referer': '$_kjyyOrigin/'},
    );
    if (loginResponse.url.contains('authserver.blcu.edu.cn') &&
        loginResponse.text().contains('pwdFromId')) {
      throw LibraryException('统一身份认证会话已失效，请重新登录。', authExpired: true);
    }
    final session = await _fetchKjyyUserInfo(throwOnError: true);
    if (session == null) {
      throw LibraryException('图书馆预约系统登录已失效，请重新登录。', authExpired: true);
    }
    _kjyySession = session;
    return session;
  }

  Future<_KjyySession?> _fetchKjyyUserInfo({bool throwOnError = false}) async {
    final response = await net.get(
      '$_kjyyApi/auth/userInfo',
      headers: {'Accept': 'application/json', 'Referer': '$_kjyyOrigin/'},
    );
    final body = response.jsonValue();
    if (body is! Map) {
      if (throwOnError) {
        throw LibraryException('图书馆预约系统用户信息解析失败，请稍后重试。');
      }
      return null;
    }
    final code = asInt(body['code'], fallback: -1);
    if (code != 0) {
      if (throwOnError && code != 300) {
        throw LibraryException(
          asString(body['message'], fallback: '图书馆预约系统登录失败（$code）。'),
        );
      }
      return null;
    }
    final data = body['data'];
    if (data is! Map) return null;
    final token = asString(data['token']);
    final accNo = asInt(data['accNo']);
    if (token.isEmpty || accNo == 0) return null;
    return _KjyySession(token: token, accNo: accNo);
  }
}

class _KjyySession {
  const _KjyySession({required this.token, required this.accNo});

  final String token;
  final int accNo;
}

String _compactDate(DateTime date) {
  return '${date.year}${twoDigits(date.month)}${twoDigits(date.day)}';
}

String _apiDateTime(DateTime date) {
  return '${formatIsoDate(date)} ${twoDigits(date.hour)}:${twoDigits(date.minute)}:00';
}

DateTime? _dateTimeOrNull(dynamic value) {
  if (value == null) return null;
  if (value is num) {
    return DateTime.fromMillisecondsSinceEpoch(value.toInt());
  }
  final text = asString(value).trim();
  if (text.isEmpty) return null;
  final number = int.tryParse(text);
  if (number != null) return DateTime.fromMillisecondsSinceEpoch(number);
  return DateTime.tryParse(text);
}

DateTime _dateTimeFromEpoch(dynamic value) {
  final date = _dateTimeOrNull(value);
  if (date != null) return date;
  final parsed = DateTime.tryParse(asString(value));
  return parsed ?? DateTime.fromMillisecondsSinceEpoch(0);
}

double _doubleOf(dynamic value) {
  if (value is num) return value.toDouble();
  return double.tryParse(asString(value)) ?? 0;
}

String? _errorMessage(Map<String, dynamic> body) {
  final errors = body['errors'];
  if (errors is List && errors.isNotEmpty) {
    final first = errors.first;
    if (first is Map) {
      final text = asString(first['message'] ?? first['description']).trim();
      if (text.isNotEmpty) return text;
    }
    final text = asString(first).trim();
    if (text.isNotEmpty) return text;
  }
  final message = asString(body['message']).trim();
  return message.isEmpty ? null : message;
}

(double?, double?) _parseCoordinate(dynamic raw) {
  final parts = asString(raw).split(',');
  if (parts.length < 2) return (null, null);
  return (double.tryParse(parts[0].trim()), double.tryParse(parts[1].trim()));
}
