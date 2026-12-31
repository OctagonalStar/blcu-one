import 'dart:async';
import 'dart:convert';

import 'package:html/parser.dart' as html_parser;

import '../models/portal_models.dart';
import '../utils/formatters.dart';
import '../utils/html_tables.dart';
import 'auth_service.dart';
import 'net_client.dart';

class EhallException implements Exception {
  EhallException(this.message);

  final String message;

  @override
  String toString() => message;
}

class EhallUser {
  const EhallUser({
    required this.account,
    required this.name,
    required this.wid,
    required this.categoryName,
  });

  final String account;
  final String name;
  final String wid;
  final String categoryName;

  factory EhallUser.fromMap(Map<String, dynamic> map) {
    return EhallUser(
      account: asString(map['userAccount']),
      name: asString(map['userName']),
      wid: asString(map['wid']),
      categoryName: asString(map['categoryName']),
    );
  }
}

class NoticeColumn {
  const NoticeColumn(this.id, this.name);

  final String id;
  final String name;
}

class NoticeItem {
  const NoticeItem({
    required this.id,
    required this.title,
    required this.column,
    required this.department,
    required this.author,
    required this.date,
    required this.summary,
    required this.pcUrl,
    required this.ydUrl,
    required this.attachments,
    required this.isTop,
  });

  final String id;
  final String title;
  final String column;
  final String department;
  final String author;
  final String date;
  final String summary;
  final String pcUrl;
  final String ydUrl;
  final String attachments;
  final bool isTop;

  factory NoticeItem.fromMap(Map<String, dynamic> map) {
    final rawTitle = asString(map['GGBT']);
    final rawSummary = asString(map['GGZY']);
    return NoticeItem(
      id: asString(map['GGDM']),
      title: _plain(rawTitle),
      column: asString(map['LMMC']),
      department: asString(map['FBBM']),
      author: asString(map['FBRXM']),
      date: formatDisplayDate(asString(map['FBSJ'])),
      summary: _plain(rawSummary),
      pcUrl: asString(map['PCURL']),
      ydUrl: asString(map['YDURL']),
      attachments: asString(map['FILE_NAME']),
      isTop: asString(map['SFZD']) == '1' || asString(map['SFZD']) == '是',
    );
  }

  static String _plain(String value) {
    if (value.trim().isEmpty) return '';
    if (value.contains('<') || value.contains('&')) {
      return htmlToPlainText(value);
    }
    return value.trim();
  }
}

class NoticePage {
  const NoticePage({
    required this.items,
    required this.totalCount,
    required this.totalPages,
  });

  final List<NoticeItem> items;
  final int totalCount;
  final int totalPages;
}

class NoticeDetail {
  const NoticeDetail({
    required this.title,
    required this.html,
    required this.plainText,
    required this.meta,
    required this.attachmentNames,
    required this.fallbackUrl,
  });

  final String title;
  final String html;
  final String plainText;
  final Map<String, String> meta;
  final List<String> attachmentNames;
  final String fallbackUrl;
}

class HallCategory {
  const HallCategory({
    required this.id,
    required this.name,
    required this.total,
  });

  final String id;
  final String name;
  final int total;

  factory HallCategory.fromMap(Map<String, dynamic> map) {
    return HallCategory(
      id: asString(map['categoryWid']),
      name: asString(map['categoryName']),
      total: asInt(map['total']),
    );
  }
}

class HallItem {
  const HallItem({
    required this.wid,
    required this.name,
    required this.department,
    required this.visitCount,
    required this.onlineServiceType,
    required this.isAuthorized,
    required this.workGuide,
    required this.iconLink,
    required this.itemNumber,
  });

  final String wid;
  final String name;
  final String department;
  final int visitCount;
  final int onlineServiceType;
  final bool isAuthorized;
  final bool workGuide;
  final String iconLink;
  final String itemNumber;

  factory HallItem.fromMap(Map<String, dynamic> map) {
    return HallItem(
      wid: asString(map['itemWid']),
      name: asString(map['itemName']),
      department: asString(map['itemDept']),
      visitCount: asInt(map['visitCount']),
      onlineServiceType: asInt(map['onlineServiceType']),
      isAuthorized: map['isAuthorized'] == 1 || map['isAuthorized'] == true,
      workGuide: map['workGuide'] == 1 || map['workGuide'] == true,
      iconLink: asString(map['iconLink']),
      itemNumber: asString(map['itemNumber']),
    );
  }
}

class HallPage {
  const HallPage({required this.items, required this.total});

  final List<HallItem> items;
  final int total;
}

class HallField {
  const HallField({
    required this.group,
    required this.name,
    required this.value,
    required this.isHtml,
  });

  final String group;
  final String name;
  final String value;
  final bool isHtml;
}

class HallServiceLink {
  const HallServiceLink({
    required this.name,
    required this.description,
    required this.url,
    required this.iconUrl,
  });

  final String name;
  final String description;
  final String url;
  final String iconUrl;
}

class HallDetail {
  const HallDetail({
    required this.itemName,
    required this.baseInfos,
    required this.noticeSections,
    required this.links,
  });

  final String itemName;
  final List<HallField> baseInfos;
  final List<HallField> noticeSections;
  final List<HallServiceLink> links;
}

class EhallApi {
  EhallApi({required this.net, required this.auth});

  final NetClient net;
  final AuthService auth;

  static const String base = 'https://ehall.blcu.edu.cn';
  static const String _noticeAppPath = 'lwPsTzggApp';

  static const List<NoticeColumn> noticeColumns = [
    NoticeColumn('', '全部'),
    NoticeColumn('eb175c243b204f5f891f638d403e084a', '校内通知'),
    NoticeColumn('55E57D0CB0EBD4D9E063034E14AC0E1F', '校内新闻'),
    NoticeColumn('68b9c12bf41a4be481f71fd6417dfd3c', '教务信息'),
    NoticeColumn('4354edaa88aa4e6c8509fed667296c8c', '研工信息'),
    NoticeColumn('c18aec616f2a4d938c270969b5664085', '学工信息'),
    NoticeColumn('3eb11ebd54984fbd931f8e832629373b', '科研动态'),
    NoticeColumn('cd1204a8a648450999b662cf08ea4f89', '组织人事'),
    NoticeColumn('06436b7ce3044f2db3eed055fc242ec0', '外事公告'),
    NoticeColumn('5a6986554b9b4be8af7a9a7f70761c39', '重要文件'),
    NoticeColumn('7071a7328dc644cebd594a88e48782c3', '理论学习'),
    NoticeColumn('3742F4103A4914D6E063034E14AC127B', '及时语公告'),
  ];

  static const String _hallCategoryCardWid = '3475133782872233';
  static const String _hallCategoryCardId =
      'CUS_CARD_BLUE_SERVICEITEMCATEGORYDETAIL';
  static const String _hallDetailCardWid = '3107612062101358';
  static const String _hallDetailCardId = 'CUS_CARD_BLCUDETAILSOFSERVICEITEMS';
  static const String _allRoles =
      '2,1346892031106392064,1346892052786749440,1,1444873365530091520';

  static const String _classCardWid = '8108751745353399';
  static const String _mealCardWid = '10593785078025764';
  static const String _reservationCardWid = '23137895683747978';
  static const String _entryCardWid = '9922098233888885';
  static const String _employmentCardWid = '052356252149151405';

  Map<String, String> _headersForPath(String path) => {
        'X-Requested-With': 'XMLHttpRequest',
        'Referer': '$base$path',
        'Origin': base,
      };

  dynamic _decodeJson(NetResponse response, String action) {
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw EhallException('$action 请求失败（${response.statusCode}）。');
    }
    final value = response.jsonValue();
    if (value == null) {
      throw EhallException('$action 返回了无法解析的数据。');
    }
    return value;
  }

  Map<String, dynamic> _asMap(dynamic value, String what) {
    if (value is Map) return Map<String, dynamic>.from(value);
    throw EhallException('$what 数据格式异常。');
  }

  void _checkRoot(Map<String, dynamic> root, String action) {
    final errcode = root['errcode']?.toString();
    if (errcode != null && errcode != '0') {
      final message = asString(root['errmsg'], fallback: '请求失败');
      throw EhallException('$action 失败：$message');
    }
  }

  /// Once its session cookie is gone the portal answers with the CAS login page
  /// instead of an error. That must trigger a silent re-authentication, not a
  /// logout for the user.
  static bool _looksLoggedOut(NetResponse response) {
    // apps.blcu.edu.cn rejects an anonymous call with a bare 401 page instead of
    // a CAS redirect, so the status code is the only reliable signal there.
    if (response.statusCode == 401) return true;
    if (response.url.contains('authserver.blcu.edu.cn')) return true;
    final body = response.text();
    // An unauthenticated WebVPN request returns the WEngine landing page.
    if (body.contains('/wengine-vpn/js/') || body.contains('无感知访问')) {
      return true;
    }
    return body.contains('pwdFromId') && body.contains('<form');
  }

  Future<Map<String, dynamic>> _getJsonMap(
    String path,
    String action, {
    Map<String, String>? query,
    bool allowRecovery = true,
  }) async {
    final uri = Uri.parse('$base$path').replace(queryParameters: query);
    var response = await net.get(
      uri.toString(),
      headers: _headersForPath('/'),
    );
    if (allowRecovery && _looksLoggedOut(response)) {
      await auth.ensureService(AuthService.ehallLoginService);
      response = await net.get(
        uri.toString(),
        headers: _headersForPath('/'),
      );
    }
    final value = _decodeJson(response, action);
    final root = _asMap(value, action);
    _checkRoot(root, action);
    return root;
  }

  Future<Map<String, dynamic>> _postJsonMap(
    String path,
    Map<String, dynamic> body,
    String action, {
    String? refererPath,
  }) async {
    final headers = _headersForPath(refererPath ?? '/default/index.html');
    var response = await net.post('$base$path', headers: headers, json: body);
    if (_looksLoggedOut(response)) {
      await auth.ensureService(AuthService.ehallLoginService);
      response = await net.post('$base$path', headers: headers, json: body);
    }
    final value = _decodeJson(response, action);
    final root = _asMap(value, action);
    _checkRoot(root, action);
    return root;
  }

  Future<EhallUser?> currentUser() async {
    String nonce() => DateTime.now().millisecondsSinceEpoch.toString();
    var root = await _getJsonMap(
      '/getLoginUser',
      '获取登录信息',
      query: {'_t': nonce()},
    );
    if (root['data'] is! Map) {
      // The portal silently returns `data: null` for an expired portal cookie
      // even while the CAS ticket is still valid, so try one ticket redemption
      // before concluding the user is logged out.
      await auth.ensureService(AuthService.ehallLoginService);
      root = await _getJsonMap(
        '/getLoginUser',
        '获取登录信息',
        query: {'_t': nonce()},
        allowRecovery: false,
      );
    }
    final data = root['data'];
    if (data is! Map) return null;
    final user = EhallUser.fromMap(Map<String, dynamic>.from(data));
    if (user.account.isEmpty && user.name.isEmpty) return null;
    return user;
  }

  static const String _curriculumBase =
      'https://apps.blcu.edu.cn/qljfwapp/sys/lwPsMyCurriculum';

  /// The portal card `CUS_CARD_BLCU_WDKB` is only a shell; the real timetable
  /// lives in the lwPsMyCurriculum app and identifies the user by a base64
  /// `encoid` plus a JSON `data` query parameter.
  Future<Timetable> fetchTimetable(String account) async {
    final normalized = account.trim();
    if (normalized.isEmpty) {
      throw EhallException('缺少登录账号，无法查询课表。');
    }
    final encoid = base64Encode(latin1.encode(normalized));
    var sessionReady = false;

    Future<Map<String, dynamic>> call(
      String file,
      Map<String, dynamic> payload,
    ) async {
      final query = Uri(
        queryParameters: {'encoid': encoid, 'data': jsonEncode(payload)},
      ).query;
      final url = '$_curriculumBase/cardData/$file.do?$query';
      final headers = {
        'X-Requested-With': 'XMLHttpRequest',
        'Referer': '$_curriculumBase/index.do',
      };
      var response = await net.post(url, headers: headers);
      if (!sessionReady || _looksLoggedOut(response)) {
        await auth.ensureService('$_curriculumBase/index.do');
        sessionReady = true;
        response = await net.post(url, headers: headers);
      }
      if (_looksLoggedOut(response)) {
        throw EhallException('查询课表需要有效的统一身份认证会话。');
      }
      final value = response.jsonValue();
      if (value is! Map) {
        throw EhallException('课表接口返回了无法解析的数据。');
      }
      final root = Map<String, dynamic>.from(value);
      if (asString(root['code'], fallback: '0') != '0') {
        throw EhallException(
          '课表查询失败：${asString(root['msg'], fallback: '未知错误')}',
        );
      }
      return root;
    }

    final term = await call('getXnxqzc', {'STUTYPE': 'ALL'});
    final termData = term['data'] is Map
        ? Map<String, dynamic>.from(term['data'] as Map)
        : <String, dynamic>{};
    if (termData.isEmpty) {
      throw EhallException('当前学期没有可用的课表数据。');
    }
    final week = asInt(termData['DQZC'], fallback: 1);
    final kb = await call('getWdkbxx', {
      'XN': asString(termData['XN']),
      'XQ': asString(termData['XQ']),
      'ZC': week,
      'ZC1': week,
      'SJBZ': 1,
      'STUTYPE': 'ALL',
    });
    return parseTimetable(termData, kb['data']);
  }

  Future<NoticePage> fetchNotices({
    required String columnId,
    required int page,
    int pageSize = 20,
  }) async {
    final root = await _postJsonMap(
      '/execTemplateMethod',
      {
        'method': 'getNoticeListByColumnId',
        'param': {
          'params': 'columnId=$columnId&pageNum=$page&pageSize=$pageSize',
          'platformType': 0,
        },
      },
      '获取通知公告',
    );
    final data = _asMap(root['data'], '通知公告');
    final nestedCode = data['code']?.toString();
    if (nestedCode != null && nestedCode != '0') {
      throw EhallException(
        '获取通知公告失败：${asString(data['msg'], fallback: '未知错误')}',
      );
    }
    final listRaw = data['data'];
    final items = <NoticeItem>[];
    if (listRaw is List) {
      for (final entry in listRaw) {
        if (entry is Map) {
          items.add(NoticeItem.fromMap(Map<String, dynamic>.from(entry)));
        }
      }
    }
    return NoticePage(
      items: items,
      totalCount: asInt(data['totalCount'], fallback: items.length),
      totalPages: asInt(data['totalPage'], fallback: page),
    );
  }

  Future<NoticeDetail> fetchNoticeDetail(NoticeItem item) async {
    if (item.id.isEmpty) {
      throw EhallException('通知编号为空。');
    }
    final detailUrl =
        'https://apps.blcu.edu.cn/qljfwapp/sys/$_noticeAppPath/ggll/'
        'loadNoticeDetailInfoNew.do?GGDM=${Uri.encodeQueryComponent(item.id)}';
    // Prefer the session already held for apps.blcu.edu.cn. Only obtain a fresh
    // ticket when that host truly has no valid session; otherwise every opened
    // notice costs an extra CAS round trip.
    var response = await net.get(
      detailUrl,
      headers: {
        'Referer': '$base/',
        'Accept': 'application/json, text/javascript, */*; q=0.01',
        'X-Requested-With': 'XMLHttpRequest',
      },
    );
    if (_looksLoggedOut(response)) {
      response = await auth.ensureService(detailUrl);
    }
    if (response.statusCode >= 400 || _looksLoggedOut(response)) {
      throw EhallException('查看通知详情需要有效的统一身份认证会话。');
    }
    final bodyText = response.text();
    final fallbackUrl = item.pcUrl.isNotEmpty
        ? item.pcUrl
        : '$base/index.html#/ggDetail?GGDM=${Uri.encodeQueryComponent(item.id)}';
    final fallbackMeta = <String, String>{
      if (item.department.isNotEmpty) '发布单位': item.department,
      if (item.date.isNotEmpty) '发布时间': item.date,
      if (item.author.isNotEmpty) '作者': item.author,
    };

    final trimmed = bodyText.trimLeft();
    if (trimmed.startsWith('{') || trimmed.startsWith('[')) {
      dynamic decoded;
      try {
        decoded = jsonDecode(trimmed);
      } catch (_) {
        decoded = null;
      }
      if (decoded != null) {
        final parsed = _extractNoticeDetailFromJson(
          decoded,
          item: item,
          fallbackMeta: fallbackMeta,
          fallbackUrl: fallbackUrl,
        );
        if (parsed != null) return parsed;
      }
    }

    final page = _extractNoticeDetailFromHtml(
      bodyText,
      item: item,
      fallbackMeta: fallbackMeta,
      fallbackUrl: fallbackUrl,
    );
    if (page != null) return page;
    throw EhallException('未能解析通知详情内容，请前往原文页面查看。');
  }

  NoticeDetail? _extractNoticeDetailFromJson(
    dynamic decoded, {
    required NoticeItem item,
    required Map<String, String> fallbackMeta,
    required String fallbackUrl,
  }) {
    final strings = <String, List<String>>{};
    final objects = <Map<String, dynamic>>[];
    void walk(dynamic value, int depth) {
      if (depth > 12) return;
      if (value is String) return;
      if (value is Map) {
        final map = Map<String, dynamic>.from(value);
        objects.add(map);
        map.forEach((key, child) {
          if (child is String) {
            strings.putIfAbsent(key, () => []).add(child);
          } else {
            walk(child, depth + 1);
          }
        });
      } else if (value is List) {
        for (final child in value) {
          walk(child, depth + 1);
        }
      }
    }

    walk(decoded, 0);
    if (strings.isEmpty) return null;

    String? pick(List<String> keys) {
      for (final key in keys) {
        final values = strings[key];
        if (values == null) continue;
        for (final value in values) {
          final clean = htmlToPlainText(value);
          if (clean.isNotEmpty) return clean.trim();
        }
      }
      return null;
    }

    String? findHtml() {
      const preferredKeys = [
        'GGNR',
        'ggnr',
        'content',
        'noticeContent',
        'CON_NR',
        'nr',
        'contents',
        'html',
        'detail',
      ];
      String? best;
      for (final key in preferredKeys) {
        for (final value in strings[key] ?? const <String>[]) {
          if (value.contains('<') && (best == null || value.length > best.length)) {
            best = value;
          }
        }
      }
      if (best != null) return best;
      for (final values in strings.values) {
        for (final value in values) {
          if ((value.contains('<p') ||
                  value.contains('<div') ||
                  value.contains('<br') ||
                  value.contains('<img')) &&
              (best == null || value.length > best.length)) {
            best = value;
          }
        }
      }
      return best;
    }

    final html = findHtml();
    if (html == null) return null;
    final title = pick(['GGBT', 'title', 'BT', 'bt', 'noticeTitle', 'name']) ??
        item.title;
    final meta = <String, String>{...fallbackMeta};
    final dept = pick(['FBBM', 'deptName', 'department', 'publishDept']);
    final date = pick(['FBSJ', 'publishTime', 'time', 'date', 'createTime']);
    final author = pick(['FBRXM', 'author', 'FBR']);
    if (dept != null && dept.isNotEmpty) meta['发布单位'] = dept;
    if (date != null && date.isNotEmpty) meta['发布时间'] = date;
    if (author != null && author.isNotEmpty) meta['作者'] = author;

    final attachments = <String>{};
    if (item.attachments.isNotEmpty) {
      for (final name in item.attachments.split(RegExp(r'[,，;；]'))) {
        final clean = name.trim();
        if (clean.isNotEmpty) attachments.add(clean);
      }
    }
    for (final object in objects) {
      final fileLike = object.entries.any((entry) {
        final key = entry.key.toLowerCase();
        return key.contains('filename') || key.contains('filename') || key.contains('file');
      });
      if (!fileLike) continue;
      final name = asString(
        object['fileName'] ??
            object['filename'] ??
            object['name'] ??
            object['FILE_NAME'],
      ).trim();
      if (name.isNotEmpty) attachments.add(name);
    }

    return NoticeDetail(
      title: title,
      html: html,
      plainText: htmlToPlainText(html),
      meta: meta,
      attachmentNames: attachments.toList(),
      fallbackUrl: fallbackUrl,
    );
  }

  NoticeDetail? _extractNoticeDetailFromHtml(
    String html, {
    required NoticeItem item,
    required Map<String, String> fallbackMeta,
    required String fallbackUrl,
  }) {
    final parser = _HtmlDetailParser(html);
    final content = parser.extractContent();
    if (content == null || content.trim().isEmpty) return null;
    final title = parser.extractTitle() ?? item.title;
    return NoticeDetail(
      title: title,
      html: content,
      plainText: htmlToPlainText(content),
      meta: {...fallbackMeta},
      attachmentNames: [
        if (item.attachments.trim().isNotEmpty) item.attachments.trim(),
      ],
      fallbackUrl: fallbackUrl,
    );
  }

  String _nonce() {
    final value =
        (DateTime.now().microsecondsSinceEpoch % 1000000000) / 1000000000.0;
    return value.toStringAsFixed(9);
  }

  Future<String> fetchCalendarHtml() async {
    for (var attempt = 0; attempt < 6; attempt++) {
      final root = await _postCardRaw(
        cardWid: '6520879853458906',
        cardId: 'SYS_CARD_RICHTEXT',
        method: 'renderData',
        param: const {'lang': 'zh_CN', 'platformType': 0},
        action: '获取校历',
      );
      final data = _asMap(root['data'], '校历');
      dynamic config = data['config'];
      for (var i = 0; i < 5 && config is String; i++) {
        final text = config.trim();
        if (!(text.startsWith('{') ||
            text.startsWith('[') ||
            text.startsWith('"'))) {
          break;
        }
        try {
          config = jsonDecode(text);
        } catch (_) {
          break;
        }
      }
      final values = <String>[];
      String? primary;
      void collect(dynamic value, int depth) {
        if (depth > 12) return;
        if (value is Map) {
          final langKey = value['langKey']?.toString();
          final langValue = value['langValue'];
          if (langValue is String && langValue.trim().isNotEmpty) {
            if (langKey == 'zh_CN') {
              primary ??= langValue;
            }
            values.add(langValue);
          }
          for (final child in value.values) {
            collect(child, depth + 1);
          }
        } else if (value is List) {
          for (final child in value) {
            collect(child, depth + 1);
          }
        } else if (value is String &&
            (value.contains('<p') ||
                value.contains('<img') ||
                value.contains('<div'))) {
          values.add(value);
        }
      }

      collect(config, 0);
      final html = primary ??
          (values.isEmpty
              ? null
              : values.reduce((a, b) => a.length >= b.length ? a : b));
      if (html != null && html.isNotEmpty) return html;
      // The portal occasionally returns an empty card config; retry with backoff.
      if (attempt < 5) {
        final delayMs = (250 * (1 << attempt)).clamp(250, 1500);
        await Future<void>.delayed(Duration(milliseconds: delayMs));
      }
    }
    throw EhallException('校历内容暂时不可用，请稍后重试。');
  }

  Future<Map<String, dynamic>> _hallCategoryCall(
    String method,
    Map<String, dynamic> param,
  ) async {
    final root = await _postJsonMap(
      '/execCardMethod/$_hallCategoryCardWid/$_hallCategoryCardId',
      {
        'cardId': _hallCategoryCardId,
        'cardWid': _hallCategoryCardWid,
        'method': method,
        'param': param,
        'n': _nonce(),
      },
      '获取办事大厅分类',
      refererPath: '/default/index.html#/hall',
    );
    final data = _asMap(root['data'], '办事大厅分类');
    final nestedCode = data['errcode']?.toString();
    if (nestedCode != null && nestedCode != '0') {
      throw EhallException(
        '获取办事大厅数据失败：${asString(data['errmsg'], fallback: '未知错误')}',
      );
    }
    return data;
  }

  Future<List<HallCategory>> fetchHallCategories() async {
    final data = await _hallCategoryCall(
      'allCateGoryList',
      const {
        'isRelate': '0',
        'roleWid': '2',
        'oneCategoryWid': 'service-subject',
        'searchValue': '',
        'lang': 'zh_CN',
        'platformType': 0,
      },
    );
    final nested = _asMap(data['data'], '办事大厅分类列表');
    final children = nested['children'];
    if (children is! List) return const [];
    return children
        .whereType<Map>()
        .map((entry) => HallCategory.fromMap(Map<String, dynamic>.from(entry)))
        .where((category) => category.id.isNotEmpty)
        .toList();
  }

  Future<HallPage> fetchHallItems({
    required String categoryId,
    required String search,
    required int page,
    int pageSize = 10,
  }) async {
    final data = await _hallCategoryCall(
      'queryItemByCategoryList',
      {
        'isRelate': '0',
        'roleWid': _allRoles,
        'allCategory': '1',
        'categoryWid': categoryId.isEmpty ? 'all' : categoryId,
        'searchKey': search,
        'pageNumber': page,
        'pageSize': pageSize,
        'visitOrder': 'desc',
        'isAuthority': false,
        'isMobileOnline': false,
        'lang': 'zh_CN',
        'platformType': 0,
      },
    );
    final listRaw = data['data'];
    final items = <HallItem>[];
    if (listRaw is List) {
      for (final entry in listRaw) {
        if (entry is Map) {
          items.add(HallItem.fromMap(Map<String, dynamic>.from(entry)));
        }
      }
    }
    return HallPage(items: items, total: asInt(data['totalSize'], fallback: items.length));
  }

  Future<HallDetail> fetchHallDetail(String wid) async {
    final root = await _postCardRaw(
      cardWid: _hallDetailCardWid,
      cardId: _hallDetailCardId,
      method: 'renderData',
      param: {'wid': wid, 'lang': 'zh_CN', 'platformType': 0},
      action: '获取办事指南',
    );
    final data = _asMap(root['data'], '办事指南');
    final itemName = asString(data['itemName']);
    final info = data['serviceItemInfo'];
    final infoMap = info is Map ? Map<String, dynamic>.from(info) : <String, dynamic>{};
    final baseInfos = <HallField>[];
    final baseRaw = infoMap['baseInfos'];
    if (baseRaw is List) {
      for (final entry in baseRaw) {
        if (entry is! Map) continue;
        final map = Map<String, dynamic>.from(entry);
        final value = map['fieldValue'];
        final text = _formatFieldValue(value);
        if (text.isEmpty) continue;
        baseInfos.add(
          HallField(
            group: asString(map['groupName'], fallback: '基本信息'),
            name: asString(map['fieldName']),
            value: text,
            isHtml: value is String && value.contains('<'),
          ),
        );
      }
    }

    final noticeSections = <HallField>[];
    final modulesRaw = infoMap['indptModuls'];
    if (modulesRaw is List) {
      for (final entry in modulesRaw) {
        if (entry is! Map) continue;
        final map = Map<String, dynamic>.from(entry);
        final value = map['fieldValue'];
        final text = _formatFieldValue(value);
        if (text.isEmpty) continue;
        noticeSections.add(
          HallField(
            group: asString(map['groupName'], fallback: '办理说明'),
            name: asString(map['fieldName']),
            value: text,
            isHtml: false,
          ),
        );
      }
    }

    final links = <HallServiceLink>[];
    final linkRaw = data['linkService'];
    if (linkRaw is List) {
      for (final entry in linkRaw) {
        if (entry is! Map) continue;
        final map = Map<String, dynamic>.from(entry);
        final url = asString(map['pcAccessUrl']);
        if (url.isEmpty) continue;
        links.add(
          HallServiceLink(
            name: asString(map['serviceName'], fallback: itemName),
            description: asString(map['serviceDesc']),
            url: url,
            iconUrl: asString(map['pcIconUrl']),
          ),
        );
      }
    }

    return HallDetail(
      itemName: itemName.isEmpty ? itemNameFromData(data) : itemName,
      baseInfos: baseInfos,
      noticeSections: noticeSections,
      links: links,
    );
  }

  String itemNameFromData(Map<String, dynamic> data) {
    final info = data['serviceItemInfo'];
    if (info is Map) return asString(info['itemName']);
    return '';
  }

  String _formatFieldValue(dynamic value) {
    if (value == null) return '';
    if (value is String) {
      final text = value.trim();
      if (text.contains('<') && text.contains('>')) {
        return htmlToPlainText(text);
      }
      return text;
    }
    if (value is Map) {
      final comments = value['comments'];
      if (comments is String && comments.trim().isNotEmpty) {
        return comments.trim();
      }
      final buffer = StringBuffer();
      value.forEach((key, child) {
        final text = _formatFieldValue(child);
        if (text.isEmpty) return;
        buffer.writeln('$key：$text');
      });
      return buffer.toString().trim();
    }
    if (value is List) {
      final parts = <String>[];
      for (final item in value) {
        final text = _formatFieldValue(item);
        if (text.isNotEmpty) parts.add(text);
      }
      return parts.join('\n');
    }
    return value.toString();
  }

  Future<Map<String, dynamic>> _postCardRaw({
    required String cardWid,
    required String cardId,
    required String method,
    required Map<String, dynamic> param,
    required String action,
  }) async {
    final response = await net.post(
      '$base/execCardMethod/$cardWid/$cardId',
      headers: _headersForPath('/default/index.html'),
      json: {
        'cardId': cardId,
        'cardWid': cardWid,
        'method': method,
        'param': param,
        'n': _nonce(),
      },
    );
    final value = _decodeJson(response, action);
    final root = _asMap(value, action);
    _checkRoot(root, action);
    return root;
  }

  Future<Map<String, dynamic>> _portalCall(
    String cardWid,
    String method, [
    Map<String, dynamic> extra = const {},
  ]) async {
    final root = await _postCardRaw(
      cardWid: cardWid,
      cardId: 'CUS_CARD_DATAPORTAL',
      method: method,
      param: {
        ...extra,
        'lang': 'zh_CN',
        'platformType': 0,
      },
      action: '获取数据门户',
    );
    final data = root['data'];
    if (data is Map) {
      return Map<String, dynamic>.from(data);
    }
    throw EhallException('数据门户返回了异常数据。');
  }

  Future<Map<String, dynamic>> portalTodayClasses(String date) {
    return _portalCall(_classCardWid, 'getBksDrkb', {'CLASS_DATE': date});
  }

  Future<Map<String, dynamic>> portalClassStats() {
    return _portalCall(_classCardWid, 'getBksKkxx');
  }

  Future<Map<String, dynamic>> portalTeacherTitles() {
    return _portalCall(_classCardWid, 'getBksJsskfb');
  }

  Future<Map<String, dynamic>> portalDiningTraffic() {
    return _portalCall(_mealCardWid, 'getGgxxGstjrccjcqk');
  }

  Future<Map<String, dynamic>> portalMealSummary() {
    return _portalCall(_mealCardWid, 'getGgxxGstjrljjcrc');
  }

  Future<Map<String, dynamic>> portalMealSchedule(String meal) {
    return _portalCall(_mealCardWid, 'getGstssjcts', {'CC': meal});
  }

  Future<Map<String, dynamic>> portalRoomReservations(String date) {
    return _portalCall(_reservationCardWid, 'getHysyy', {'RQ': date});
  }

  Future<List<Map<String, dynamic>>> portalVenueAvailability(String date) async {
    final data = await _portalCall(
      _reservationCardWid,
      'queryLeaveAppointInfo',
      {'queryDate': date},
    );
    final raw = data['resultData'];
    if (raw is String) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          return decoded
              .whereType<Map>()
              .map((entry) => Map<String, dynamic>.from(entry))
              .toList();
        }
      } catch (_) {
        return const [];
      }
    }
    if (raw is List) {
      return raw
          .whereType<Map>()
          .map((entry) => Map<String, dynamic>.from(entry))
          .toList();
    }
    return const [];
  }

  Future<Map<String, dynamic>> portalEntryPeople() {
    return _portalCall(_entryCardWid, 'getGgxRyts');
  }

  Future<Map<String, dynamic>> portalEntryVehicles() {
    return _portalCall(_entryCardWid, 'getGgxClts');
  }

  Future<Map<String, dynamic>> portalEmploymentOverview() {
    return _portalCall(_employmentCardWid, 'getBksJyfb');
  }

  Future<Map<String, dynamic>> portalPostgraduateDestinations() {
    return _portalCall(_employmentCardWid, 'getBksKyyxfb');
  }

  Future<Map<String, dynamic>> portalOverseasDestinations() {
    return _portalCall(_employmentCardWid, 'getBksCgfb');
  }

  Future<List<Map<String, dynamic>>> fetchLibrarySeatAreas() async {
    final response = await net.get(
      '$base/ic-web/openApi/seat/area',
      headers: _headersForPath('/default/index.html'),
    );
    final value = _decodeJson(response, '获取图书馆座位');
    final root = _asMap(value, '图书馆座位');
    final code = root['code'];
    if (code != null && code.toString() != '0') {
      throw EhallException(
        '获取图书馆座位失败：${asString(root['message'], fallback: '未知错误')}',
      );
    }
    return asMapList(root['data']);
  }

  Future<Map<String, dynamic>> fetchLibraryRoom() async {
    final response = await net.get(
      '$base/ic-web/openApi/room',
      headers: _headersForPath('/default/index.html'),
    );
    final value = _decodeJson(response, '获取研讨室座位');
    final root = _asMap(value, '研讨室座位');
    final code = root['code'];
    if (code != null && code.toString() != '0') {
      throw EhallException(
        '获取研讨室座位失败：${asString(root['message'], fallback: '未知错误')}',
      );
    }
    return _asMap(root['data'], '研讨室座位');
  }
}

class _HtmlDetailParser {
  _HtmlDetailParser(this.html);

  final String html;

  String? extractTitle() {
    final patterns = [
      RegExp(r'<h1[^>]*>([\s\S]*?)</h1>', caseSensitive: false),
      RegExp(
        r'''class=["'][^"']*(?:article-title|detail-title|content-title|title)[^"']*["'][^>]*>([\s\S]*?)<''',
        caseSensitive: false,
      ),
      RegExp(r'<title[^>]*>([\s\S]*?)</title>', caseSensitive: false),
    ];
    for (final pattern in patterns) {
      final match = pattern.firstMatch(html);
      if (match == null) continue;
      final title = htmlToPlainText(match.group(1) ?? '');
      if (title.isNotEmpty) return title;
    }
    return null;
  }

  String? extractContent() {
    try {
      final document = html_parser.parse(html);
      const selectors = [
        '.article-content',
        '.article_content',
        '.content',
        '#content',
        '.notice-content',
        '.detail-content',
        '.detail',
        '.con',
        'article',
      ];
      for (final selector in selectors) {
        final element = document.querySelector(selector);
        if (element == null) continue;
        final inner = element.innerHtml.trim();
        if (inner.isEmpty) continue;
        if (htmlToPlainText(inner).length < 20) continue;
        return inner;
      }
      final body = document.body?.innerHtml.trim();
      if (body != null && body.isNotEmpty) return body;
    } catch (_) {
      // Fall through to regex cleanup for malformed pages.
    }
    final body = RegExp(r'<body[^>]*>([\s\S]*?)</body>', caseSensitive: false)
        .firstMatch(html);
    final content = body?.group(1) ?? html;
    final stripped = content
        .replaceAll(
          RegExp(r'<script[\s\S]*?</script>', caseSensitive: false),
          '',
        )
        .replaceAll(
          RegExp(r'<style[\s\S]*?</style>', caseSensitive: false),
          '',
        )
        .trim();
    return stripped.isEmpty ? null : stripped;
  }
}
