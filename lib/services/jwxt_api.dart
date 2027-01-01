import 'dart:convert';

import 'package:gbk_codec/gbk_codec.dart';
import 'package:html/parser.dart' as html_parser;

import '../utils/html_tables.dart';
import 'auth_service.dart';
import 'net_client.dart';

class JwxtException implements Exception {
  JwxtException(this.message, {this.authExpired = false});

  final String message;
  final bool authExpired;

  @override
  String toString() => message;
}

class SelectionSource {
  const SelectionSource({
    required this.key,
    required this.label,
    required this.actionType,
    required this.preActionType,
  });

  final String key;
  final String label;
  final String actionType;
  final String preActionType;
}

const List<SelectionSource> selectionSources = [
  SelectionSource(
    key: 'school',
    label: '校任选课',
    actionType: '3',
    preActionType: '3',
  ),
  SelectionSource(
    key: 'dept',
    label: '系任选课',
    actionType: '4',
    preActionType: '4',
  ),
  SelectionSource(
    key: 'plan',
    label: '计划课程',
    actionType: '1',
    preActionType: '1',
  ),
  SelectionSource(
    key: 'program',
    label: '培养方案',
    actionType: '2',
    preActionType: '2',
  ),
  SelectionSource(
    key: 'retake',
    label: '重修课程',
    actionType: '14',
    preActionType: '14',
  ),
];

/// The selection table repeats each eligibility label before every value, e.g.
/// `允许年级 2024级 允许年级 2025级`, which floods the card. Group the values
/// under a single label: `允许年级 2024级 / 2025级`.
String condenseCourseRestriction(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return '';
  final labels = RegExp(r'(允许\S+)\s').allMatches(text).toList();
  if (labels.length < 2) return text;
  final groups = <String, List<String>>{};
  for (var i = 0; i < labels.length; i++) {
    final label = labels[i].group(1)!;
    final start = labels[i].end;
    final end = i + 1 < labels.length ? labels[i + 1].start : text.length;
    final value = text.substring(start, end).trim();
    if (value.isEmpty) continue;
    final values = groups.putIfAbsent(label, () => <String>[]);
    if (!values.contains(value)) values.add(value);
  }
  if (groups.isEmpty) return text;
  return groups.entries
      .map((entry) {
        final shown = entry.value.take(3).join(' / ');
        final extra = entry.value.length > 3
            ? ' 等 ${entry.value.length} 项'
            : '';
        return '${entry.key} $shown$extra';
      })
      .join('；');
}

class SelectionCourse {
  const SelectionCourse({
    required this.kch,
    required this.kxh,
    required this.kcm,
    required this.group,
    required this.credit,
    required this.attribute,
    required this.examType,
    required this.teacher,
    required this.remaining,
    required this.mode,
    required this.control,
    required this.restriction,
    required this.weeks,
    required this.weekday,
    required this.periods,
    required this.sessions,
    required this.campus,
    required this.building,
    required this.classroom,
    required this.selectable,
  });

  final String kch;
  final String kxh;
  final String kcm;
  final String group;
  final String credit;
  final String attribute;
  final String examType;
  final String teacher;
  final String remaining;
  final String mode;
  final String control;
  final String restriction;
  final String weeks;
  final String weekday;
  final String periods;
  final String sessions;
  final String campus;
  final String building;
  final String classroom;
  final bool selectable;

  String get kcId => '${kch}_$kxh';
}

class SelectionPage {
  const SelectionPage({
    required this.items,
    required this.currentPage,
    required this.totalPages,
    required this.message,
  });

  final List<SelectionCourse> items;
  final int currentPage;
  final int totalPages;
  final String message;
}

class JwxtTablePage {
  const JwxtTablePage({
    required this.tables,
    required this.message,
    required this.plainText,
  });

  final List<ParsedTable> tables;
  final String message;
  final String plainText;
}

class WithdrawAction {
  const WithdrawAction({
    required this.uri,
    required this.label,
    required this.message,
    required this.rowText,
  });

  final String uri;
  final String label;
  final String message;
  final String rowText;
}

class WithdrawPage {
  const WithdrawPage({
    required this.tables,
    required this.actions,
    required this.message,
  });

  final List<ParsedTable> tables;
  final List<WithdrawAction> actions;
  final String message;
}

class JwxtMenuItem {
  const JwxtMenuItem({
    required this.code,
    required this.name,
    required this.action,
  });

  final String code;
  final String name;
  final String action;
}

class JwxtExamSection {
  const JwxtExamSection({
    required this.menu,
    required this.tables,
    required this.message,
    required this.plainText,
  });

  final JwxtMenuItem menu;
  final List<ParsedTable> tables;
  final String message;
  final String plainText;
}

class JwxtExamDiscovery {
  const JwxtExamDiscovery({
    required this.menus,
    required this.examMenus,
    required this.sections,
  });

  final List<JwxtMenuItem> menus;
  final List<JwxtMenuItem> examMenus;
  final List<JwxtExamSection> sections;
}

class JwxtApi {
  JwxtApi({required this.net, required this.auth});

  final NetClient net;
  final AuthService auth;

  static const String base = 'https://jwxt.blcu.edu.cn';
  static const String _casService = 'http://jwxt.blcu.edu.cn/casLogin.jsp';

  bool _sessionReady = false;
  bool _selectionContextReady = false;

  Map<String, String> get _headers => const {
        'Referer': '$base/menu/mainFrame.jsp',
        'Origin': base,
        'Accept':
            'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
      };

  Future<void> _ensureSession() async {
    if (_sessionReady) return;
    await auth.ensureService(_casService);
    _sessionReady = true;
  }

  Future<NetResponse> _send(
    String method,
    String target, {
    Map<String, String>? form,
  }) async {
    await _ensureSession();
    final resolved = Uri.parse(base).resolve(target).toString();
    if (method == 'POST') {
      return net.post(
        resolved,
        headers: _headers,
        form: form,
      );
    }
    return net.get(resolved, headers: _headers);
  }

  // gbk_codec ships two decoders: `gbk` maps single bytes, `gbk_bytes` decodes
  // real GBK pairs. Only the latter produces readable Chinese.
  static String decodeHtml(List<int> bytes) {
    try {
      return utf8.decode(bytes);
    } catch (_) {
      return gbk_bytes.decode(bytes);
    }
  }

  String _decodeHtml(List<int> bytes) => decodeHtml(bytes);

  bool _isLoggedOut(String html) {
    return html.contains('请您登录后再使用') ||
        html.contains('请先登录后再使用') ||
        html.contains('登录超时') ||
        (html.contains('pwdFromId') && html.contains('authserver'));
  }

  void _resetSession() {
    _sessionReady = false;
    _selectionContextReady = false;
  }

  String _checkAuthenticated(String html) {
    if (_isLoggedOut(html)) {
      _resetSession();
      throw JwxtException('教务系统会话已失效，请重新登录后重试。', authExpired: true);
    }
    return html;
  }

  /// `_sessionReady` is only a local hint and can outlive the server-side URP
  /// session (idle timeout, sticky-route change), so a rejected page re-issues
  /// a CAS ticket once before giving up.
  Future<String> _getHtml(String target) async {
    for (var attempt = 0;; attempt++) {
      final response = await _send('GET', target);
      if (response.statusCode < 200 || response.statusCode >= 400) {
        throw JwxtException('教务系统请求失败（${response.statusCode}）。');
      }
      final html = _decodeHtml(response.bytes);
      if (!_isLoggedOut(html)) return html;
      _resetSession();
      if (attempt >= 1) {
        throw JwxtException('教务系统会话已失效，请重新登录后重试。', authExpired: true);
      }
    }
  }

  Future<void> _ensureSelectionContext() async {
    if (_selectionContextReady) return;
    final html = await _getHtml('/xkAction.do');
    final document = html_parser.parse(html);
    final radios = document.querySelectorAll('input[name="fajhh"]');
    if (radios.isNotEmpty) {
      final radio = radios.first;
      final fajhh = (radio.attributes['value'] ?? '').trim();
      final xdlxdm = (radio.attributes['id'] ?? '').trim();
      if (fajhh.isNotEmpty) {
        final uri = StringBuffer('/xkAction.do?actionType=-1')
          ..write('&fajhh=${Uri.encodeQueryComponent(fajhh)}');
        if (xdlxdm.isNotEmpty) {
          uri.write('&xdlxdm=${Uri.encodeQueryComponent(xdlxdm)}');
        }
        await _getHtml(uri.toString());
      }
      _selectionContextReady = true;
      return;
    }

    final locationMatch = RegExp(
      r'''actionType=-1[^"'\s<>]*''',
    ).firstMatch(html);
    if (locationMatch != null) {
      final candidate = locationMatch.group(0);
      if (candidate != null && candidate.contains('fajhh=')) {
        await _getHtml('/xkAction.do?$candidate');
      }
    }
    _selectionContextReady = true;
  }

  Future<SelectionPage> fetchSelectionCourses(
    SelectionSource source, {
    int page = 1,
  }) async {
    await _ensureSelectionContext();
    final String path;
    if (source.key == 'program') {
      path = page <= 1
          ? '/xkAction.do?actionType=2&pageNumber=-1&oper1=ori'
          : '/xkAction.do?actionType=2&pageNumber=$page&oper1=ori';
    } else if (source.key == 'plan' && page <= 1) {
      path = '/xkAction.do?actionType=1';
    } else if (source.key == 'retake' && page <= 1) {
      path = '/xkAction.do?actionType=14&pageNumber=-1';
    } else {
      path = '/xkAction.do?actionType=${source.actionType}&pageNumber=$page';
    }
    final html = await _getHtml(path);
    final items = _parseSelectionRows(html);
    final totalPages = _parseTotalPages(html);
    final message = items.isEmpty ? _extractPageMessage(html) : '';
    return SelectionPage(
      items: items,
      currentPage: page,
      totalPages: totalPages,
      message: message,
    );
  }

  List<SelectionCourse> _parseSelectionRows(String html) {
    final document = html_parser.parse(html);
    final items = <SelectionCourse>[];
    final seen = <String>{};
    for (final tr in document.querySelectorAll('tr')) {
      final cells = tr.children
          .where((element) => element.localName == 'td')
          .toList();
      if (cells.length < 20) continue;
      final texts = cells.map(nodeText).toList();
      if (texts.any((text) => text == '课程号') &&
          texts.any((text) => text == '课程名')) {
        continue;
      }
      final kch = texts[2].trim();
      final kcm = texts[3].trim();
      if (kch.isEmpty && kcm.isEmpty) continue;
      final kxh = texts[4].trim();
      final checkbox = tr.querySelector('input[name="kcId"]');
      final remaining = texts[9].trim();
      final selectable = checkbox != null && remaining != '0';
      final id = '${kch}_$kxh';
      if (!seen.add(id)) continue;
      items.add(
        SelectionCourse(
          kch: kch,
          kxh: kxh,
          kcm: kcm,
          group: texts[1].trim(),
          credit: texts[5].trim(),
          attribute: texts[6].trim(),
          examType: texts[7].trim(),
          teacher: texts[8].trim(),
          remaining: remaining,
          mode: texts[10].trim(),
          control: texts[11].trim(),
          restriction: texts[12].trim(),
          weeks: texts[13].trim(),
          weekday: texts[14].trim(),
          periods: texts[15].trim(),
          sessions: texts[16].trim(),
          campus: texts[17].trim(),
          building: texts[18].trim(),
          classroom: texts[19].trim(),
          selectable: selectable,
        ),
      );
    }
    return items;
  }

  int _parseTotalPages(String html) {
    final matches = RegExp(r'共\s*(\d+)\s*页').allMatches(html).toList();
    if (matches.isEmpty) return 1;
    var total = 1;
    for (final match in matches) {
      final value = int.tryParse(match.group(1) ?? '') ?? 1;
      if (value > total) total = value;
    }
    return total < 1 ? 1 : total;
  }

  Future<String> enrollCourse({
    required SelectionSource source,
    required SelectionCourse course,
  }) async {
    await _ensureSelectionContext();
    final response = await _send(
      'POST',
      '/xkAction.do',
      form: {
        'kcId': course.kcId,
        'preActionType': source.preActionType,
        'actionType': '9',
      },
    );
    final html = _decodeHtml(response.bytes);
    _checkAuthenticated(html);
    final message = _extractPageMessage(html);
    return message.isEmpty ? '选课请求已提交，请刷新已选结果确认。' : message;
  }

  Future<JwxtTablePage> fetchSelectedCourses() async {
    await _ensureSelectionContext();
    return _fetchTablePage('/xkAction.do?actionType=6');
  }

  Future<WithdrawPage> fetchWithdrawPage() async {
    await _ensureSelectionContext();
    final html = await _getHtml('/xkAction.do?actionType=7');
    final tables = parseHtmlTables(html);
    final actions = _extractWithdrawActions(html);
    return WithdrawPage(
      tables: tables,
      actions: actions,
      message: tables.isEmpty && actions.isEmpty ? _extractPageMessage(html) : '',
    );
  }

  Future<String> withdrawCourse(WithdrawAction action) async {
    final response = await _send('GET', action.uri);
    final html = _checkAuthenticated(_decodeHtml(response.bytes));
    final message = _extractPageMessage(html);
    return message.isEmpty ? '退课请求已提交，请刷新已选结果确认。' : message;
  }

  List<WithdrawAction> _extractWithdrawActions(String html) {
    final document = html_parser.parse(html);
    final actions = <WithdrawAction>[];
    final seen = <String>{};

    void addAction(String uri, String label, String message, String rowText) {
      final cleaned = _decodeHtmlEntities(uri).trim();
      if (cleaned.isEmpty) return;
      final resolved = Uri.parse(base).resolve(cleaned).toString();
      if (!seen.add(resolved)) return;
      actions.add(
        WithdrawAction(
          uri: resolved,
          label: label,
          message: message,
          rowText: rowText,
        ),
      );
    }

    for (final element in document.querySelectorAll('[onclick], a[href]')) {
      final onclick = element.attributes['onclick'] ?? '';
      final href = element.attributes['href'] ?? '';
      final combined = '$onclick $href';
      if (!combined.contains('checkDel') &&
          !combined.contains('actionType=10')) {
        continue;
      }
      String? uri;
      String message = '';
      final check = RegExp(
        r'''checkDel\s*\(\s*(['"])(.*?)\1\s*,\s*(['"])(.*?)\3\s*\)''',
      ).firstMatch(combined);
      if (check != null) {
        message = check.group(2) ?? '';
        uri = check.group(4);
      }
      if (uri == null || uri.isEmpty) {
        final relative = RegExp(
          r'''['"]([^'"]*xkAction\.do\?[^'"]*actionType=10[^'"]*)['"]''',
        ).firstMatch(combined);
        uri = relative?.group(1);
      }
      if (uri == null || uri.isEmpty) {
        final direct = RegExp(
          r'''xkAction\.do\?[^"')\s]*actionType=10[^"')\s]*''',
        ).firstMatch(combined);
        uri = direct?.group(0);
      }
      if (uri == null || uri.isEmpty) continue;
      var rowText = '';
      var current = element.parent;
      while (current != null) {
        if (current.localName == 'tr') {
          rowText = nodeText(current);
          break;
        }
        current = current.parent;
      }
      final label = nodeText(element);
      addAction(uri, label, message, rowText);
    }

    if (actions.isEmpty) {
      final pattern = RegExp(
        r'''checkDel\s*\(\s*(['"])(.*?)\1\s*,\s*(['"])(.*?)\3\s*\)''',
      );
      for (final match in pattern.allMatches(html)) {
        addAction(match.group(4) ?? '', '退课', match.group(2) ?? '', '');
      }
    }
    return actions;
  }

  String _decodeHtmlEntities(String value) {
    return value
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>');
  }

  Future<JwxtTablePage> fetchCurrentSemesterGrades() {
    return _fetchTablePage('/bxqcjcxAction.do?mytype=bxqcj');
  }

  Future<JwxtTablePage> fetchAllGrades() {
    return _fetchTablePage(
      '/gradeLnAllAction.do?type=ln&oper=sxinfo&lnsxdm=001',
    );
  }

  Future<JwxtTablePage> fetchFailedGrades() {
    return _fetchTablePage('/gradeLnAllAction.do?type=ln&oper=bjg');
  }

  Future<JwxtTablePage> fetchStudentInfo() {
    return _fetchTablePage('/xjInfoAction.do?oper=xjxx');
  }

  Future<JwxtTablePage> _fetchTablePage(String path) async {
    final html = await _getHtml(path);
    final tables = parseHtmlTables(html);
    final plainText = _pageText(html);
    return JwxtTablePage(
      tables: tables,
      message: tables.isEmpty ? _extractPageMessage(html) : '',
      plainText: plainText,
    );
  }

  Future<List<JwxtMenuItem>> discoverMenuItems() async {
    final html = await _getHtml('/menu/menu.jsp');
    final items = <JwxtMenuItem>[];
    final seen = <String>{};

    void addItem(String code, String name, String action) {
      final cleanName = normalizeHtmlText(name);
      final cleanAction = action.trim();
      if (cleanAction.isEmpty || cleanAction.startsWith('#')) return;
      if (RegExp(r'(logout|save|delete|remove|submit)', caseSensitive: false)
          .hasMatch(cleanAction)) {
        return;
      }
      final dedupKey = '$code|$cleanName|$cleanAction';
      if (!seen.add(dedupKey)) return;
      items.add(JwxtMenuItem(code: code, name: cleanName, action: cleanAction));
    }

    final arrayPattern = RegExp(
      r'''[\[,]\s*["']?(\d{6,12})["']?\s*,\s*["']([^"']+)["']\s*,\s*["']([^"']+)["']''',
    );
    for (final match in arrayPattern.allMatches(html)) {
      addItem(
        match.group(1) ?? '',
        match.group(2) ?? '',
        match.group(3) ?? '',
      );
    }

    final document = html_parser.parse(html);
    for (final anchor in document.querySelectorAll('a[href], [onclick]')) {
      final label = nodeText(anchor);
      var action = anchor.attributes['href'] ?? '';
      if (action.isEmpty || action.startsWith('javascript:')) {
        final onclick = anchor.attributes['onclick'] ?? '';
        final match = RegExp(
          r'''['"]([^'"]*(?:Action\.do|\.do\?)[^'"]*)['"]''',
        ).firstMatch(onclick);
        action = match?.group(1) ?? '';
      }
      if (action.isEmpty || action.startsWith('javascript:')) continue;
      addItem('', label, action);
    }

    for (final element in document.querySelectorAll('[onclick]')) {
      final onclick = element.attributes['onclick'] ?? '';
      final match =
          RegExp(r'''['"]([^'"]*(?:Action\.do|\.do\?)[^'"]*)['"]''')
              .firstMatch(onclick);
      if (match != null) {
        addItem('', nodeText(element), match.group(1) ?? '');
      }
    }
    return items;
  }

  Future<JwxtExamDiscovery> discoverExamSections() async {
    final menus = await discoverMenuItems();
    final examPattern = RegExp(r'考试|考务|准考证');
    final examMenus = menus
        .where((item) =>
            item.action.isNotEmpty && examPattern.hasMatch(item.name))
        .toList();
    final sections = <JwxtExamSection>[];
    for (final menu in examMenus.take(5)) {
      try {
        final html = await _getHtml(menu.action);
        final tables = parseHtmlTables(html);
        final plainText = _pageText(html);
        final message =
            tables.isEmpty ? _extractPageMessage(html) : '';
        sections.add(
          JwxtExamSection(
            menu: menu,
            tables: tables,
            message: message,
            plainText: plainText,
          ),
        );
      } catch (error) {
        if (error is JwxtException && error.authExpired) rethrow;
        sections.add(
          JwxtExamSection(
            menu: menu,
            tables: const [],
            message: '无法加载该考务菜单：$error',
            plainText: '',
          ),
        );
      }
    }
    return JwxtExamDiscovery(
      menus: menus,
      examMenus: examMenus,
      sections: sections,
    );
  }

  String _extractPageMessage(String html) {
    final document = html_parser.parse(html);
    final strongTexts = <String>[];
    for (final element in document.querySelectorAll('strong')) {
      final text = nodeText(element);
      if (text.isNotEmpty && !strongTexts.contains(text)) {
        strongTexts.add(text);
      }
    }
    if (strongTexts.isNotEmpty) return strongTexts.join(' ');

    final plain = _pageText(html);
    final keywordMatch = RegExp(
      r'([^。；\n]{0,40}(?:对不起|不允许|超过|失败|错误|不能|无法|未查询到|没有)[^。；\n]{0,80})',
    ).firstMatch(plain);
    if (keywordMatch != null) return keywordMatch.group(1)?.trim() ?? '';
    return plain.length > 160 ? '${plain.substring(0, 160)}…' : plain;
  }

  String _pageText(String html) {
    final document = html_parser.parse(html);
    for (final element in document.querySelectorAll('script, style, noscript')) {
      element.remove();
    }
    return normalizeHtmlText(document.body?.text ?? document.text ?? '');
  }
}
