import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;

class ParsedTable {
  const ParsedTable({
    required this.rows,
    this.header,
  });

  final List<String>? header;
  final List<List<String>> rows;

  bool get isEmpty => rows.isEmpty && (header == null || header!.isEmpty);
}

String normalizeHtmlText(String input) {
  return input
      .replaceAll('\u00a0', ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

String nodeText(dom.Element? element) {
  if (element == null) return '';
  return normalizeHtmlText(element.text);
}

String htmlToPlainText(String html) {
  final fragment = html_parser.parseFragment(html);
  return normalizeHtmlText(fragment.text ?? '');
}

List<ParsedTable> parseHtmlTables(String html) {
  final document = html_parser.parse(html);
  final tables = <ParsedTable>[];
  for (final table in document.querySelectorAll('table')) {
    if (table.querySelector('table') != null) continue;
    final parsed = _parseTable(table);
    if (parsed != null) tables.add(parsed);
  }
  return tables;
}

ParsedTable? _parseTable(dom.Element table) {
  final trs = table.querySelectorAll('tr');
  if (trs.isEmpty) return null;

  final grid = <List<String>>[];
  var activeSpans = <int, _SpanEntry>{};
  var firstRowHasTh = false;

  for (final tr in trs) {
    final cells = tr.children
        .where((element) =>
            element.localName == 'td' || element.localName == 'th')
        .toList();
    if (cells.isEmpty) continue;
    if (grid.isEmpty && cells.any((cell) => cell.localName == 'th')) {
      firstRowHasTh = true;
    }

    final row = <String>[];
    var column = 0;

    void consumeActiveSpan() {
      while (activeSpans.containsKey(column)) {
        final span = activeSpans[column]!;
        row.add(span.text);
        if (span.remaining <= 1) {
          activeSpans.remove(column);
        } else {
          span.remaining -= 1;
        }
        column += 1;
      }
    }

    for (final cell in cells) {
      consumeActiveSpan();
      final text = nodeText(cell);
      final colspan = int.tryParse(cell.attributes['colspan'] ?? '') ?? 1;
      final rowspan = int.tryParse(cell.attributes['rowspan'] ?? '') ?? 1;
      final safeColspan = colspan.clamp(1, 50);
      final safeRowspan = rowspan.clamp(1, 200);
      for (var offset = 0; offset < safeColspan; offset++) {
        row.add(text);
        if (safeRowspan > 1) {
          activeSpans[column + offset] = _SpanEntry(text, safeRowspan - 1);
        }
      }
      column += safeColspan;
    }
    consumeActiveSpan();
    while (activeSpans.keys.any((key) => key >= column)) {
      if (activeSpans.containsKey(column)) {
        consumeActiveSpan();
      } else {
        row.add('');
        column += 1;
      }
    }

    while (row.isNotEmpty && row.last.isEmpty) {
      row.removeLast();
    }
    if (row.isNotEmpty) grid.add(row);
    // Avoid retaining entries that were only registered on the last row.
    activeSpans.removeWhere((key, value) => value.remaining <= 0);
  }

  if (grid.isEmpty) return null;
  final maxColumns = grid.fold<int>(0, (max, row) {
    return row.length > max ? row.length : max;
  });
  if (maxColumns < 2) return null;
  final totalText = grid.expand((row) => row).join('').trim();
  if (totalText.isEmpty) return null;

  for (final row in grid) {
    while (row.length < maxColumns) {
      row.add('');
    }
  }

  List<String>? header;
  var rows = grid;
  if (firstRowHasTh) {
    header = grid.first;
    rows = grid.skip(1).toList();
  } else if (grid.length >= 2 && maxColumns >= 3) {
    final first = grid.first;
    final looksLikeHeader = first.every((cell) {
      final text = cell.trim();
      if (text.isEmpty) return false;
      if (text.length > 16) return false;
      if (RegExp(r'^\d+(\.\d+)?$').hasMatch(text)) return false;
      return true;
    });
    if (looksLikeHeader) {
      header = first;
      rows = grid.skip(1).toList();
    }
  }

  if (rows.isEmpty && (header == null || header.isEmpty)) return null;
  return ParsedTable(header: header, rows: rows);
}

class _SpanEntry {
  _SpanEntry(this.text, this.remaining);

  final String text;
  int remaining;
}

class MenuLink {
  const MenuLink({
    required this.label,
    required this.url,
    this.code = '',
  });

  final String code;
  final String label;
  final String url;
}

List<MenuLink> parseMenuLinks(
  String html, {
  required Uri? baseUrl,
  String? onlyTextPattern,
}) {
  final document = html_parser.parse(html);
  final pattern =
      onlyTextPattern == null ? null : RegExp(onlyTextPattern, caseSensitive: false);
  final result = <MenuLink>[];
  final seen = <String>{};

  void add(String label, String rawUrl, {String code = ''}) {
    final clean = normalizeHtmlText(label);
    final target = rawUrl.trim();
    if (clean.isEmpty || target.isEmpty) return;
    if (pattern != null && !pattern.hasMatch(clean)) return;
    if (target.startsWith('javascript:') || target.startsWith('#')) return;
    if (RegExp(r'(logout|exit|delete|remove|save|submit|edit|update)',
            caseSensitive: false)
        .hasMatch(target)) {
      return;
    }
    final resolved = baseUrl == null ? target : baseUrl.resolve(target).toString();
    if (!seen.add(resolved)) return;
    result.add(MenuLink(code: code, label: clean, url: resolved));
  }

  for (final anchor in document.querySelectorAll('a[href], a[onclick]')) {
    final label = nodeText(anchor);
    var url = anchor.attributes['href'] ?? '';
    if (url.isEmpty || url == '#' || url.startsWith('javascript:')) {
      final onclick = anchor.attributes['onclick'] ?? '';
      final match = RegExp(r'''['"]([^'"]*\.php\?[^'"]+)['"]''').firstMatch(onclick);
      url = match?.group(1) ?? '';
    }
    add(label, url);
  }

  for (final element in document.querySelectorAll('[onclick]')) {
    final label = nodeText(element);
    final onclick = element.attributes['onclick'] ?? '';
    final match = RegExp(r'''['"]([^'"]*\.php\?[^'"]+)['"]''').firstMatch(onclick);
    if (match != null) add(label, match.group(1) ?? '');
  }

  final rawPattern = RegExp(
    r'''((?:main|index|list|show|info)?\.?php\?[^"'\s<>]+)''',
    caseSensitive: false,
  );
  for (final match in rawPattern.allMatches(html)) {
    final url = match.group(1);
    if (url != null) add(url, url);
  }

  return result;
}
