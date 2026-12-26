import 'package:blcu_one/services/webvpn.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('WebVpn host codec', () {
    const vectors = {
      'authserver.blcu.edu.cn': '77726476706e69737468656265737421f1e2559434357a467b1ac7ae9456367bb17dced52481',
      'ehall.blcu.edu.cn':
          '77726476706e69737468656265737421f5ff40902b7e6a5c7d1dc7a99c406d36f8',
      'apps.blcu.edu.cn':
          '77726476706e69737468656265737421f1e7518f693264536b468ca88d1b203b',
      'jwxt.blcu.edu.cn':
          '77726476706e69737468656265737421fae05988693264536b468ca88d1b203b',
      'tyjx.blcu.edu.cn':
          '77726476706e69737468656265737421e4ee4b84693264536b468ca88d1b203b',
      'lib.blcu.edu.cn':
          '77726476706e69737468656265737421fcfe43d2253c6b45300d8db9d6562d',
      'libkjyy.blcu.edu.cn': '77726476706e69737468656265737421fcfe43972d29711e7c048ab9d6502720eb40a3',
    };

    test('encodes known hosts', () {
      for (final entry in vectors.entries) {
        expect(WebVpn.encodeHost(entry.key), entry.value, reason: entry.key);
      }
    });

    test('decodes known hosts and round-trips', () {
      for (final entry in vectors.entries) {
        expect(WebVpn.decodeHost(entry.value), entry.key, reason: entry.key);
        expect(WebVpn.decodeHost(WebVpn.encodeHost(entry.key)), entry.key);
      }
    });

    test('rejects invalid encoded hosts', () {
      expect(WebVpn.decodeHost(''), isNull);
      expect(WebVpn.decodeHost('1234'), isNull);
      expect(WebVpn.decodeHost('${'77' * 16}abc'), isNull);
    });
  });

  group('WebVpn URL handling', () {
    const authEncoded =
        '77726476706e69737468656265737421f1e2559434357a467b1ac7ae9456367bb17dced52481';
    const ehallEncoded =
        '77726476706e69737468656265737421f5ff40902b7e6a5c7d1dc7a99c406d36f8';

    test('rewrites proxied hosts and leaves others alone', () {
      final uri = WebVpn.encodeUri(
        Uri.parse(
          'https://ehall.blcu.edu.cn/login?service=https%3A%2F%2Fehall.blcu.edu.cn%2Flogin',
        ),
      );
      expect(
        uri.toString(),
        'https://vpn.blcu.edu.cn/https/$ehallEncoded/login?service=https%3A%2F%2Fehall.blcu.edu.cn%2Flogin',
      );

      final auth = Uri.parse('https://authserver.blcu.edu.cn/authserver/login');
      expect(WebVpn.encodeUri(auth), auth);

      final external = Uri.parse('https://example.com/path');
      expect(WebVpn.encodeUri(external), external);
    });

    test('supports non-default ports and fragment', () {
      final proxy = WebVpn.encodeUri(
        Uri.parse('http://jwxt.blcu.edu.cn:8080/a/b?x=1#frag'),
      );
      expect(proxy.host, WebVpn.gatewayHost);
      expect(proxy.path, startsWith('/http-8080/'));
      expect(proxy.query, 'x=1');
      expect(proxy.fragment, 'frag');
      expect(proxy.toString(), contains('/http-8080/'));
      expect(
        WebVpn.unwrap(proxy).toString(),
        'http://jwxt.blcu.edu.cn:8080/a/b?x=1#frag',
      );
    });

    test('unwraps user-provided proxied URLs', () {
      final proxied = Uri.parse(
        'https://vpn.blcu.edu.cn/https/$authEncoded/authserver/login?service=https%3A%2F%2Fvpn.blcu.edu.cn%2Flogin%3Fcas_login%3Dtrue',
      );
      final logical = WebVpn.unwrap(proxied);
      expect(
        logical.toString(),
        'https://authserver.blcu.edu.cn/authserver/login?service=https%3A%2F%2Fvpn.blcu.edu.cn%2Flogin%3Fcas_login%3Dtrue',
      );
      expect(WebVpn.normalizeInput(proxied), logical);
    });

    test('leaves non-proxy gateway URLs untouched', () {
      expect(WebVpn.unwrap(Uri.parse('https://vpn.blcu.edu.cn/login')), isNull);
      expect(
        WebVpn.unwrap(Uri.parse('https://vpn.blcu.edu.cn/fingerprint')),
        isNull,
      );
      expect(WebVpn.unwrap(Uri.parse('https://ehall.blcu.edu.cn/')), isNull);
    });

    test('resolves absolute, root-relative and proxied redirects', () {
      final transport = Uri.parse(
        'https://vpn.blcu.edu.cn/https/$ehallEncoded/default/index.html',
      );

      expect(
        WebVpn.resolveLocation(
          transport,
          '/https/$authEncoded/authserver/login?service=x',
        ),
        'https://authserver.blcu.edu.cn/authserver/login?service=x',
      );
      expect(
        WebVpn.resolveLocation(transport, '../login?ticket=ST-1'),
        'https://ehall.blcu.edu.cn/login?ticket=ST-1',
      );
      expect(
        WebVpn.resolveLocation(transport, 'https://vpn.blcu.edu.cn/login'),
        'https://vpn.blcu.edu.cn/login',
      );
      expect(
        WebVpn.resolveLocation(transport, 'https://ehall.blcu.edu.cn/login'),
        'https://ehall.blcu.edu.cn/login',
      );
    });
  });
}
