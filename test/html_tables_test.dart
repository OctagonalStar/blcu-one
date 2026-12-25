import 'package:blcu_one/utils/html_tables.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parses table headers and expands rowspans', () {
    const html = '''
<table>
  <tr><th>课程</th><th>教师</th><th>时间</th></tr>
  <tr><td rowspan="2">数据结构</td><td>张老师</td><td>周一</td></tr>
  <tr><td>李老师</td><td>周三</td></tr>
</table>
''';
    final tables = parseHtmlTables(html);
    expect(tables, hasLength(1));
    expect(tables.single.header, ['课程', '教师', '时间']);
    expect(tables.single.rows, [
      ['数据结构', '张老师', '周一'],
      ['数据结构', '李老师', '周三'],
    ]);
  });

  test('keeps two-column key-value tables without a header', () {
    const html = '''
<table>
  <tr><td>姓名</td><td>张三</td></tr>
  <tr><td>学院</td><td>外国语学部</td></tr>
</table>
''';
    final tables = parseHtmlTables(html);
    expect(tables, hasLength(1));
    expect(tables.single.header, isNull);
    expect(tables.single.rows, [
      ['姓名', '张三'],
      ['学院', '外国语学部'],
    ]);
  });

  test('extracts module links from anchors and inline scripts', () {
    const html = '''
<a href="main.php?module=sport&title=dengji">课外锻炼</a>
<a href="javascript:void(0)" onclick="openPage('index.php?module=user&title=profile')">个人中心</a>
<script>var url = 'main.php?module=notice&title=list';</script>
''';
    final links = parseMenuLinks(
      html,
      baseUrl: Uri.parse('https://tyjx.blcu.edu.cn/main.php'),
    );
    final urls = links.map((link) => link.url).toList();
    expect(
      urls,
      contains(
        'https://tyjx.blcu.edu.cn/main.php?module=sport&title=dengji',
      ),
    );
    expect(urls.any((url) => url.contains('module=user')), isTrue);
    expect(urls.any((url) => url.contains('module=notice')), isTrue);
  });
}
