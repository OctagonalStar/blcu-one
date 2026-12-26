import 'dart:convert';

import 'package:gbk_codec/gbk_codec.dart';
import 'package:html/parser.dart' as html_parser;

import '../utils/formatters.dart';
import '../utils/html_tables.dart';
import 'auth_service.dart';
import 'net_client.dart';

class TyjxException implements Exception {
  TyjxException(this.message, {this.authExpired = false});

  final String message;
  final bool authExpired;

  @override
  String toString() => message;
}

class TyjxLink {
  const TyjxLink({required this.label, required this.url});

  final String label;
  final String url;
}

class TyjxPageSection {
  const TyjxPageSection({
    required this.title,
    required this.tables,
    required this.plainText,
  });

  final String title;
  final List<ParsedTable> tables;
  final String plainText;
}

class TyjxResult {
  const TyjxResult({
    required this.sections,
    required this.links,
    required this.message,
  });

  final List<TyjxPageSection> sections;
  final List<TyjxLink> links;
  final String message;
}

class TyjxService {
  TyjxService({required this.net, required this.auth});

  final NetClient net;
  final AuthService auth;

  static const String base = 'https://tyjx.blcu.edu.cn';
  static final RegExp _exerciseKeyword = RegExp(
    r'课外锻炼|锻炼|阳光长跑|跑步|里程|公里|km|打卡|运动',
    caseSensitive: false,
  );
  static final RegExp _broadSportKeyword = RegExp(
    r'体育|运动|体测|健康|成绩|锻炼|跑步|阳光|课外',
  );
  static final RegExp _unsafeAction = RegExp(
    r'save|del|delete|remove|update|add|edit|submit|refresh|recalc|recal|'
    r'clear|deal|cheat|upload|sync|apply|choose|fill|change|set|output|'
    r'attrefresh|attrecalc|attclear|attcheat|attdeal',
    caseSensitive: false,
  );

  Map<String, String> _headers({String? referer}) => {
        'Referer': referer ?? '$base/main.php',
        'Accept':
            'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
      };

  String _decode(List<int> bytes) {
    try {
      return utf8.decode(bytes);
    } catch (_) {
      try {
        return gbk_bytes.decode(bytes);
      } catch (_) {
        return utf8.decode(bytes, allowMalformed: true);
      }
    }
  }

  bool _isLoginPage(String url, String html) {
    return url.contains('authserver.blcu.edu.cn') ||
        url.contains('/login.php') ||
        html.contains('pwdFromId') ||
        html.contains('name="studentpassword"') ||
        html.contains('name="studentno"');
  }

  /// phpCAS binds a ticket to the exact URL it redirected to, so a ticket
  /// taken for the site root is rejected with 401 by module pages. The service
  /// string has to be read back from the redirect the server itself produced.
  String? _casServiceOf(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null || !uri.host.contains('authserver')) return null;
    final service = uri.queryParameters['service'];
    return (service == null || service.isEmpty) ? null : service;
  }

  bool _needsReauth(NetResponse response) {
    if (response.statusCode == 401) return true;
    return _isLoginPage(response.url, _decode(response.bytes));
  }

  /// phpCAS only validates a ticket for the exact `service` string PHP printed
  /// into its own redirect, so read it back from a single non-followed hop
  /// instead of guessing from the URL we happened to request.
  Future<String?> _discoverService(String url) async {
    final probe = await net.get(
      url,
      headers: _headers(),
      followRedirects: false,
    );
    final location = probe.location;
    if (location == null || location.isEmpty) return null;
    return _casServiceOf(Uri.parse(url).resolve(location).toString());
  }

  Future<NetResponse> _getPage(String url, {String? referer}) async {
    var response = await net.get(
      url,
      headers: _headers(referer: referer),
      followRedirects: true,
    );
    if (_needsReauth(response)) {
      final service = await _discoverService(url);
      if (service != null) {
        await auth.ensureService(service);
        response = await net.get(
          url,
          headers: _headers(referer: referer),
          followRedirects: true,
        );
      }
    }
    return response;
  }

  Future<String> _loadMainHtml() async {
    final response = await _getPage('$base/main.php');
    if (response.statusCode != 200) {
      throw TyjxException('体育系统返回异常状态（${response.statusCode}）。');
    }
    final html = _decode(response.bytes);
    if (_needsReauth(response)) {
      throw TyjxException('体育系统会话已失效，请重新登录后重试。', authExpired: true);
    }
    return html;
  }

  Future<TyjxResult> fetchExerciseData() async {
    final mainHtml = await _loadMainHtml();
    final links = _extractLinks(mainHtml, '$base/main.php');
    final sections = <TyjxPageSection>[];
    final fallbackSections = <TyjxPageSection>[];
    final notes = <String>[];

    final mainTables = parseHtmlTables(mainHtml);
    final mainText = _plainPageText(mainHtml);
    if (_exerciseKeyword.hasMatch(mainText) ||
        mainTables.any((table) => _tableContainsKeyword(table))) {
      final mainApis = _discoverApiUrls(mainHtml, '$base/main.php');
      final extra = await _loadApis(mainApis);
      sections.add(
        TyjxPageSection(
          title: '体育系统首页',
          tables: [...mainTables, ...extra.tables],
          plainText: _mergeTexts([mainText, extra.text]),
        ),
      );
    }

    final rankedLinks = _rankLinks(links);
    var attempts = 0;
    for (final link in rankedLinks) {
      if (attempts >= 8 || sections.length >= 4) break;
      attempts += 1;
      try {
        final response = await _getPage(link.url);
        if (response.statusCode != 200) continue;
        final html = _decode(response.bytes);
        if (_needsReauth(response)) continue;
        final section = await _buildSection(link, html, response.url);
        if (section == null) continue;
        final relevant = _exerciseKeyword.hasMatch(
              '${section.title}\n${section.plainText}\n${_tablesText(section.tables)}',
            ) ||
            _exerciseKeyword.hasMatch(link.label) ||
            _exerciseKeyword.hasMatch(link.url);
        if (relevant) {
          sections.add(section);
        } else {
          fallbackSections.add(section);
        }
      } catch (_) {
        // A single inaccessible module should not prevent checking the others.
      }
    }

    if (sections.isEmpty) {
      if (fallbackSections.isNotEmpty) {
        sections.addAll(fallbackSections.take(2));
      } else if (mainTables.isNotEmpty ||
          _broadSportKeyword.hasMatch(mainText)) {
        sections.add(
          TyjxPageSection(
            title: '体育系统首页',
            tables: mainTables,
            plainText: _trimText(mainText, 2500),
          ),
        );
      }
    }

    if (sections.isEmpty) {
      notes.add('未能自动定位到课外锻炼数据页面，可在系统页面内查看其他模块。');
    }

    return TyjxResult(
      sections: sections,
      links: links,
      message: notes.join(' '),
    );
  }

  List<TyjxLink> _extractLinks(String html, String pageUrl) {
    final document = html_parser.parse(html);
    final result = <TyjxLink>[];
    final byUrl = <String, int>{};

    void add(String label, String rawUrl) {
      var url = _decodeEntities(rawUrl.trim());
      if (url.isEmpty || url.startsWith('javascript:') || url.startsWith('#')) {
        return;
      }
      if (RegExp(r'(logout|login|error)', caseSensitive: false)
          .hasMatch(url)) {
        return;
      }
      if (!url.contains('module=') && !url.contains('title=')) return;
      final resolved =
          Uri.parse(pageUrl).resolve(url).toString().replaceAll('&amp;', '&');
      final cleanLabel = normalizeHtmlText(label);
      final existingIndex = byUrl[resolved];
      if (existingIndex != null) {
        if (result[existingIndex].label.isEmpty && cleanLabel.isNotEmpty) {
          result[existingIndex] = TyjxLink(label: cleanLabel, url: resolved);
        }
        return;
      }
      byUrl[resolved] = result.length;
      result.add(TyjxLink(label: cleanLabel, url: resolved));
    }

    for (final element in document.querySelectorAll('a[href], a[onclick]')) {
      var raw = element.attributes['href'] ?? '';
      if (raw.isEmpty || raw.startsWith('javascript:')) {
        final onclick = element.attributes['onclick'] ?? '';
        final match =
            RegExp(r'''['"]([^'"]*(?:main|index)\.php\?[^'"]+)['"]''')
                .firstMatch(onclick);
        raw = match?.group(1) ?? '';
      }
      final label = nodeText(element).isNotEmpty
          ? nodeText(element)
          : (element.attributes['title'] ?? '');
      add(label, raw);
    }

    for (final element in document.querySelectorAll('iframe[src]')) {
      add('', element.attributes['src'] ?? '');
    }

    final rawPattern = RegExp(
      r'''(?:main|index)\.php\?[^"'\s<>\\]+''',
      caseSensitive: false,
    );
    for (final match in rawPattern.allMatches(html)) {
      add('', match.group(0) ?? '');
    }
    return result;
  }

  List<TyjxLink> _rankLinks(List<TyjxLink> links) {
    int score(TyjxLink link) {
      final haystack = '${link.label} ${link.url}';
      var value = 0;
      if (RegExp(r'课外锻炼|锻炼|跑步|阳光|里程|公里').hasMatch(haystack)) {
        value += 100;
      }
      if (RegExp(r'体育|运动|体测|健康|成绩', caseSensitive: false)
          .hasMatch(haystack)) {
        value += 40;
      }
      if (RegExp(r'exercise|run|sport|paobu|duanlian|dengji', caseSensitive: false)
          .hasMatch(haystack)) {
        value += 30;
      }
      return value;
    }

    final ranked = [...links]..sort((a, b) => score(b).compareTo(score(a)));
    return ranked;
  }

  String _moduleTitle(String html, TyjxLink link) {
    if (link.label.trim().isNotEmpty) return link.label.trim();
    final document = html_parser.parse(html);
    final title = nodeText(document.querySelector('title'));
    if (title.isNotEmpty) return title;
    final heading = nodeText(
      document.querySelector('.ibox-title, .page-header, h1, h2, h3'),
    );
    if (heading.isNotEmpty) return heading;
    return '体育系统';
  }

  Future<TyjxPageSection?> _buildSection(
    TyjxLink link,
    String html,
    String pageUrl,
  ) async {
    final pageTables = parseHtmlTables(html);
    final pageText = _plainPageText(html);
    final apis = _discoverApiUrls(html, pageUrl);
    final apiContent = await _loadApis(apis);
    final tables = [...pageTables, ...apiContent.tables];
    final text = _mergeTexts([pageText, apiContent.text]);
    if (tables.isEmpty && text.trim().isEmpty) return null;
    return TyjxPageSection(
      title: _moduleTitle(html, link),
      tables: tables,
      plainText: _trimText(text, 5000),
    );
  }

  List<String> _discoverApiUrls(String html, String pageUrl) {
    final urls = <String>[];
    final seen = <String>{};
    final pattern = RegExp(r'''(?:\.\./)?(?:app/)?api\.php\?[^"'\s<>\\]+''');
    for (final match in pattern.allMatches(html)) {
      var raw = _decodeEntities(match.group(0) ?? '');
      if (raw.isEmpty) continue;
      final resolved = Uri.parse(pageUrl).resolve(raw).toString();
      final uri = Uri.tryParse(resolved);
      if (uri == null) continue;
      final action = uri.queryParameters['action'] ?? '';
      if (action.isEmpty || _unsafeAction.hasMatch(action)) continue;
      if (!uri.queryParameters.containsKey('module') ||
          !uri.queryParameters.containsKey('file')) {
        continue;
      }
      if (seen.add(resolved)) urls.add(resolved);
      if (urls.length >= 8) break;
    }
    return urls;
  }

  Future<_ExtractedContent> _loadApis(List<String> urls) async {
    final tables = <ParsedTable>[];
    final texts = <String>[];
    for (final url in urls.take(6)) {
      try {
        final response = await _getPage(url);
        if (response.statusCode != 200) continue;
        final finalUri = Uri.tryParse(response.url);
        if (finalUri != null &&
            finalUri.path.toLowerCase().endsWith('/error.php')) {
          continue;
        }
        final body = _decode(response.bytes).trim();
        if (body.isEmpty ||
            body.contains('ACCESS UNAUTHORIZED') ||
            body.contains('禁止越权访问')) {
          continue;
        }
        final extracted = _extractResponsiveContent(body);
        tables.addAll(extracted.tables);
        if (extracted.text.isNotEmpty) texts.add(extracted.text);
      } catch (_) {
        // Continue with remaining safe data endpoints.
      }
    }
    return _ExtractedContent(tables: tables, text: _mergeTexts(texts));
  }

  _ExtractedContent _extractResponsiveContent(String body) {
    final trimmed = body.trim();
    if (trimmed.startsWith('{') || trimmed.startsWith('[')) {
      try {
        dynamic decoded = jsonDecode(trimmed);
        for (var i = 0; i < 3 && decoded is String; i++) {
          final text = decoded.trim();
          if (!(text.startsWith('{') || text.startsWith('['))) break;
          decoded = jsonDecode(text);
        }
        return _extractJsonContent(decoded);
      } catch (_) {
        // Not JSON, fall through to HTML parsing.
      }
    }
    final tables = parseHtmlTables(body);
    final text = _plainPageText(body);
    return _ExtractedContent(tables: tables, text: text);
  }

  _ExtractedContent _extractJsonContent(dynamic value) {
    final tables = <ParsedTable>[];
    final lines = <String>[];

    void walk(dynamic current, String label, int depth) {
      if (depth > 8 || current == null) return;
      if (current is String) {
        final text = current.trim();
        if (text.isEmpty) return;
        if (text.contains('<table') || text.contains('<tr')) {
          tables.addAll(parseHtmlTables(text));
          final plain = htmlToPlainText(text);
          if (plain.isNotEmpty) lines.add(plain);
        } else if (text.contains('<') && text.contains('>')) {
          final plain = htmlToPlainText(text);
          if (plain.isNotEmpty) lines.add(plain);
        } else {
          final prefix = label.isEmpty ? '' : '$label：';
          lines.add('$prefix$text');
        }
        return;
      }
      if (current is Map) {
        final map = Map<String, dynamic>.from(current);
        final listEntries = <MapEntry<String, List>>[];
        for (final entry in map.entries) {
          if (entry.value is List) {
            final list = entry.value as List;
            if (list.isNotEmpty && list.every((item) => item is Map)) {
              listEntries.add(MapEntry(entry.key, list));
              continue;
            }
          }
          if (entry.value is Map || entry.value is List) {
            walk(entry.value, entry.key, depth + 1);
          } else if (entry.value != null) {
            if (const {'status', 'msg', 'count', 'mem', 'fn', 'flag'}
                .contains(entry.key)) {
              continue;
            }
            final text = asString(entry.value).trim();
            if (text.isNotEmpty) {
              lines.add('${entry.key}：$text');
            }
          }
        }
        for (final entry in listEntries) {
          final rows = entry.value;
          final columns = <String>[];
          for (final row in rows) {
            if (row is Map) {
              for (final key in row.keys) {
                final column = key.toString();
                if (!columns.contains(column)) columns.add(column);
              }
            }
          }
          if (columns.isEmpty) continue;
          final header = columns.take(14).toList();
          final tableRows = <List<String>>[];
          for (final row in rows) {
            if (row is! Map) continue;
            tableRows.add([
              for (final column in header) asString(row[column]).trim(),
            ]);
          }
          if (tableRows.isNotEmpty) {
            tables.add(ParsedTable(header: header, rows: tableRows));
          }
        }
        return;
      }
      if (current is List) {
        final primitive = current.where((item) => item is! Map && item is! List);
        if (primitive.isNotEmpty) {
          lines.add(primitive.map((item) => asString(item)).join('、'));
        }
        for (final child in current) {
          if (child is Map || child is List) {
            walk(child, label, depth + 1);
          }
        }
      }
    }

    if (value is Map) {
      final map = Map<String, dynamic>.from(value);
      final status = asString(map['status']);
      if (status.isNotEmpty) {
        final msg = asString(map['msg']);
        if (status.toUpperCase() == 'ERROR') {
          lines.add('接口返回：${msg.isEmpty ? '查询失败' : msg}');
          return _ExtractedContent(tables: const [], text: lines.join('\n'));
        }
      }
    }
    walk(value, '', 0);
    return _ExtractedContent(tables: tables, text: lines.join('\n'));
  }

  String _plainPageText(String html) {
    final document = html_parser.parse(html);
    for (final element
        in document.querySelectorAll('script, style, noscript, nav')) {
      element.remove();
    }
    final content = document.querySelector('#mainContent') ?? document.body;
    if (content == null) return '';
    for (final element in content.querySelectorAll('[style], [hidden]')) {
      final style = element.attributes['style'] ?? '';
      if (element.attributes.containsKey('hidden') ||
          RegExp(r'display\s*:\s*none', caseSensitive: false)
              .hasMatch(style)) {
        element.remove();
      }
    }
    final spaced = content.innerHtml.replaceAllMapped(
      RegExp(r'</(?:td|th|tr|div|p|li|h[1-6])>|<br\s*/?>',
          caseSensitive: false),
      (match) => '${match[0]} ',
    );
    return normalizeHtmlText(html_parser.parseFragment(spaced).text ?? '');
  }

  String _mergeTexts(List<String> parts) {
    final result = <String>[];
    for (final part in parts) {
      final text = part.trim();
      if (text.isNotEmpty && !result.contains(text)) result.add(text);
    }
    return result.join('\n\n');
  }

  String _trimText(String text, int maxChars) {
    if (text.length <= maxChars) return text;
    return '${text.substring(0, maxChars)}…';
  }

  bool _tableContainsKeyword(ParsedTable table) {
    final text = _tablesText([table]);
    return _exerciseKeyword.hasMatch(text);
  }

  String _tablesText(List<ParsedTable> tables) {
    final buffer = StringBuffer();
    for (final table in tables) {
      if (table.header != null) buffer.write(table.header!.join(' '));
      for (final row in table.rows) {
        buffer.write('\n${row.join(' ')}');
      }
    }
    return buffer.toString();
  }

  String _decodeEntities(String value) {
    return value
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>');
  }
}

class _ExtractedContent {
  const _ExtractedContent({required this.tables, required this.text});

  final List<ParsedTable> tables;
  final String text;
}
