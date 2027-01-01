import 'package:blcu_one/services/jwxt_api.dart';
import 'package:blcu_one/services/net_client.dart';
import 'package:blcu_one/widgets/common.dart';
import 'package:flutter_test/flutter_test.dart';

final authLogin =
    Uri.parse('https://authserver.blcu.edu.cn/authserver/login');
final authTicketCheck =
    Uri.parse('https://authserver.blcu.edu.cn/authserver/common/openSliderCaptcha.htl');
final appsDetail = Uri.parse(
  'https://apps.blcu.edu.cn/qljfwapp/sys/app/ggll/loadNoticeDetailInfoNew.do',
);
final ehallUser = Uri.parse('https://ehall.blcu.edu.cn/getLoginUser');

void main() {
  test('strips school-supplied colors so dark mode stays readable', () {
    const html = '<p style="color:#333333;background:#ffffff;font-size:14px">正文</p>'
        '<table bgcolor="#ffffff"><tr><td><font color="#000000">内容</font></td></tr></table>';
    final cleaned = sanitizeHtmlForTheme(html);

    expect(cleaned, isNot(contains('color')));
    expect(cleaned, isNot(contains('background')));
    expect(cleaned, contains('font-size:14px'));
    expect(cleaned, contains('正文'));
    expect(cleaned, contains('内容'));
  });

  test('decodes real GBK page bytes instead of mojibake', () {
    // GBK bytes of 请您登录后再使用, as returned by jwxt.blcu.edu.cn.
    const bytes = <int>[
      0xC7, 0xEB, 0xC4, 0xFA, 0xB5, 0xC7, 0xC2,
      0xBC, 0xBA, 0xF3, 0xD4, 0xD9, 0xCA, 0xB9, 0xD3, 0xC3,
    ];

    final text = JwxtApi.decodeHtml(bytes);

    expect(text, '请您登录后再使用');
    expect(text, isNot(contains('Çë')));
  });

  test('splits comma-folded Set-Cookie headers', () {
    final parts = NetClient.splitSetCookieHeader(
      'PHPSESSID=abc123; path=/, PHPSESSID_NS_Sig=sig456; path=/; HttpOnly',
    );

    expect(parts, hasLength(2));
    expect(parts.first, startsWith('PHPSESSID=abc123'));
    expect(parts.last, startsWith('PHPSESSID_NS_Sig=sig456'));
  });

  test('scopes cookies by domain and path like a browser', () {
    final net = NetClient();
    net.storeSetCookies(authLogin, [
      'CASTGC=TGT-123; Path=/authserver',
      'SESSION_ID=aaa; Path=/authserver; HttpOnly',
    ]);
    net.storeSetCookies(appsDetail, ['SESSION_ID=bbb; Path=/qljfwapp']);

    // Same name on two hosts and two paths must stay independent.
    expect(net.cookieHeaderFor(authLogin), contains('CASTGC=TGT-123'));
    expect(net.cookieHeaderFor(authTicketCheck), contains('CASTGC=TGT-123'));
    expect(net.cookieHeaderFor(appsDetail), 'SESSION_ID=bbb');
    expect(net.cookieHeaderFor(ehallUser), isNull);
  });

  test('clearing one path never drops the CAS login on another', () {
    final net = NetClient();
    net.storeSetCookies(authLogin, ['CASTGC=TGT-123; Path=/authserver']);
    net.storeSetCookies(appsDetail, ['SESSION_ID=bbb; Path=/qljfwapp']);

    // apps.blcu.edu.cn deletes its own session after an anonymous 401.
    net.storeSetCookies(
      Uri.parse('https://apps.blcu.edu.cn/qljfwapp/'),
      ['SESSION_ID=; Max-Age=0; Path=/qljfwapp'],
    );

    expect(net.cookieHeaderFor(appsDetail), isNull);
    expect(net.cookieHeaderFor(authLogin), contains('CASTGC=TGT-123'));
  });

  test('only treats the Unix epoch expiry as a deletion', () {
    final net = NetClient();

    net.storeSetCookies(ehallUser, [
      'CASTGC=TGT-123; Path=/; Expires=Thu, 01 Jan 1970 00:00:10 GMT',
    ]);
    expect(net.cookieHeaderFor(ehallUser), isNull);

    net.storeSetCookies(ehallUser, [
      'WISCPSID=xyz; Path=/; Expires=Fri, 25 Dec 2099 00:00:00 GMT',
    ]);
    expect(net.cookieHeaderFor(ehallUser), contains('WISCPSID=xyz'));
  });

  test('condenses repeated eligibility labels in course restrictions', () {
    const raw =
        '允许年级 2024级 允许年级 2025级 允许系所专业 国际政治与传播学院 '
        '允许系所专业 国际关系学院';
    expect(
      condenseCourseRestriction(raw),
      '允许年级 2024级 / 2025级；允许系所专业 国际政治与传播学院 / 国际关系学院',
    );
    expect(condenseCourseRestriction('仅限重修学生'), '仅限重修学生');
  });

  test('round-trips the cookie jar through export and import', () {
    final source = NetClient();
    source.storeSetCookies(authLogin, ['CASTGC=TGT-123; Path=/authserver']);
    source.storeSetCookies(
      Uri.parse('https://tyjx.blcu.edu.cn/index.php'),
      ['PHPSESSID=php1; Path=/', 'PHPSESSID_NS_Sig=sig1; Path=/'],
    );

    final restored = NetClient();
    restored.importCookies(source.exportCookies());

    expect(
      restored.cookieHeaderFor(authLogin),
      contains('CASTGC=TGT-123'),
    );
    expect(
      restored.cookieHeaderFor(Uri.parse('https://tyjx.blcu.edu.cn/main.php')),
      allOf(contains('PHPSESSID=php1'), contains('PHPSESSID_NS_Sig=sig1')),
    );
  });
}
