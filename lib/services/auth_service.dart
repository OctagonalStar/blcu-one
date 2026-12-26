import 'dart:async';
import 'dart:convert';

import '../utils/html_tables.dart';
import 'captcha_solver.dart';
import 'net_client.dart';
import 'webvpn.dart';

class AuthException implements Exception {
  AuthException(this.message);

  final String message;

  @override
  String toString() => message;
}

class AuthService {
  AuthService(this.net);

  final NetClient net;

  static const String authOrigin = 'https://authserver.blcu.edu.cn';
  static const String loginPagePath = '/authserver/login';
  static const String ehallLoginService = 'https://ehall.blcu.edu.cn/login';
  static const String webVpnOrigin = WebVpn.gatewayOrigin;
  static const String webVpnLoginService =
      'https://vpn.blcu.edu.cn/login?cas_login=true';

  // The mobile login template drops the `id` attributes and swaps the slider for
  // an image captcha, so pin the desktop template whose flow is verified.
  static const Map<String, String> _authHeaders = {
    'User-Agent': NetClient.desktopUserAgent,
    'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
    'Accept-Language': 'zh-CN,zh;q=0.9,en;q=0.6',
  };

  String get _loginEndpoint => '$authOrigin$loginPagePath';

  Uri _loginUriForService(String serviceUrl) {
    return Uri(
      scheme: 'https',
      host: 'authserver.blcu.edu.cn',
      path: loginPagePath,
      queryParameters: {'service': serviceUrl},
    );
  }

  Future<NetResponse> _captchaRequest(String path) {
    return net.get(
      '$authOrigin$path',
      headers: {
        ..._authHeaders,
        'X-Requested-With': 'XMLHttpRequest',
        'Referer': _loginEndpoint,
      },
    );
  }

  Future<void> login(String username, String password) async {
    final account = username.trim();
    if (account.isEmpty) {
      throw AuthException('请输入学号或工号。');
    }
    if (password.isEmpty) {
      throw AuthException('请输入统一身份认证密码。');
    }

    final useWebVpn = net.webVpnEnabled;
    final initialUri = _loginUriForService(ehallLoginService);
    var pageResponse = await net.get(
      initialUri.toString(),
      followRedirects: false,
      headers: _authHeaders,
    );

    if (pageResponse.statusCode >= 300 && pageResponse.statusCode < 400) {
      final location = pageResponse.location;
      if (useWebVpn) {
        if (location == null || location.isEmpty) {
          throw AuthException('登录响应异常，请稍后重试。');
        }
        await ensureWebVpnSession();
        final followed = await net.get(
          location,
          followRedirects: true,
          headers: {..._authHeaders, 'Referer': '$authOrigin/'},
        );
        if (_isWebVpnLoginUrl(followed.url)) {
          throw AuthException('WebVPN 登录失败，请稍后重试。');
        }
        return;
      }
      // A valid CASTGC cookie already exists: follow the ticket redirect.
      await net.get(
        initialUri.toString(),
        followRedirects: true,
        headers: {..._authHeaders, 'Referer': '$authOrigin/'},
      );
      return;
    }

    var pageHtml = pageResponse.text();
    if (!pageHtml.contains('pwdFromId')) {
      pageResponse = await net.get(
        initialUri.toString(),
        followRedirects: true,
        headers: {..._authHeaders, 'Referer': '$authOrigin/'},
      );
      pageHtml = pageResponse.text();
    }

    final formBlock = RegExp(
      r'''<form[^>]*id=["']pwdFromId["'][\s\S]*?</form>''',
      caseSensitive: false,
    ).firstMatch(pageHtml)?.group(0);
    if (formBlock == null) {
      throw AuthException('无法解析统一身份认证登录页，请稍后重试。');
    }

    final salt = _hiddenInputValue(formBlock, 'pwdEncryptSalt');
    final execution = _hiddenInputValue(formBlock, 'execution');
    final lt = _hiddenInputValue(formBlock, 'lt') ?? '';
    if (salt == null || salt.isEmpty || execution == null || execution.isEmpty) {
      throw AuthException('统一身份认证页面缺少必要参数，请稍后重试。');
    }

    final pageUrl = pageResponse.url;
    var captchaPassed = false;
    Object? lastCaptchaError;

    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        final captchaResponse = await _captchaRequest(
          '/authserver/common/openSliderCaptcha.htl',
        );
        final captchaData = captchaResponse.jsonValue();
        if (captchaData is! Map) {
          throw AuthException('获取滑块验证失败，请稍后重试。');
        }
        final bigImage = captchaData['bigImage'];
        final smallImage = captchaData['smallImage'];
        if (bigImage is! String || smallImage is! String) {
          throw AuthException('滑块验证数据异常，请稍后重试。');
        }

        final solution = CaptchaSolver.solve(
          bigImageBase64: bigImage,
          smallImageBase64: smallImage,
        );
        final tracks = CaptchaSolver.buildTracks(solution.moveLength);
        final totalDuration = CaptchaSolver.totalTrackDuration(tracks);
        await Future<void>.delayed(
          Duration(milliseconds: totalDuration + 80),
        );

        final payload = CaptchaSolver.buildSliderPayload(
          moveLength: solution.moveLength,
          tracks: tracks,
        );
        final sign = CaptchaSolver.encryptAes(payload, solution.key);
        final verifyResponse = await net.post(
          '$authOrigin/authserver/common/verifySliderCaptcha.htl',
          headers: {
            ..._authHeaders,
            'X-Requested-With': 'XMLHttpRequest',
            'Referer': pageUrl,
            'Origin': authOrigin,
          },
          form: {'sign': sign},
        );
        final verifyData = verifyResponse.jsonValue();
        if (verifyData is Map && verifyData['errorCode'] == 1) {
          captchaPassed = true;
          break;
        }
      } catch (error) {
        lastCaptchaError = error;
      }
    }

    if (!captchaPassed) {
      if (lastCaptchaError is AuthException) {
        throw lastCaptchaError;
      }
      throw AuthException('滑块验证未通过，请稍后重试。');
    }

    final encryptedPassword = CaptchaSolver.encryptAes(password, salt);
    final postResponse = await net.post(
      pageUrl,
      headers: {
        ..._authHeaders,
        'Referer': pageUrl,
        'Origin': authOrigin,
        'X-Requested-With': 'XMLHttpRequest',
      },
      form: {
        'username': account,
        'password': encryptedPassword,
        'cllt': 'userNameLogin',
        'dllt': 'generalLogin',
        'lt': lt,
        'execution': execution,
        '_eventId': 'submit',
        'rmShown': '1',
      },
      followRedirects: false,
    );

    if (postResponse.statusCode >= 300 && postResponse.statusCode < 400) {
      final location = postResponse.location;
      if (location == null || location.isEmpty) {
        throw AuthException('登录响应异常，请稍后重试。');
      }
      final nextUri = Uri.parse(postResponse.url).resolve(location);
      if (useWebVpn) {
        await ensureWebVpnSession();
      }
      final followed = await net.get(
        nextUri.toString(),
        followRedirects: true,
        headers: {'Referer': pageUrl},
      );
      if (_isWebVpnLoginUrl(followed.url)) {
        throw AuthException('WebVPN 登录失败，请稍后重试。');
      }
      final finalHtml = followed.text();
      if (finalHtml.contains('pwdFromId') &&
          followed.url.contains('authserver.blcu.edu.cn')) {
        throw AuthException(_extractLoginError(finalHtml) ?? '登录失败，请检查账号和密码。');
      }
      return;
    }

    final errorText = _extractLoginError(postResponse.text());
    throw AuthException(errorText ?? '登录失败，请检查学号或工号与密码。');
  }

  static bool _isWebVpnLoginUrl(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null || uri.host.toLowerCase() != WebVpn.gatewayHost) {
      return false;
    }
    return _isWebVpnLoginPath(uri.path);
  }

  static bool _isWebVpnLoginPath(String path) {
    return path == '/login' ||
        path == '/fingerprint' ||
        path.startsWith('/login/');
  }

  bool _hasWebVpnTicketCookie() {
    final snapshot = net.cookieSnapshot;
    for (final entry in snapshot.entries) {
      if (!entry.key.toLowerCase().contains(WebVpn.gatewayHost)) continue;
      if (entry.value.keys.any(
        (name) => name.startsWith('wengine_vpn_ticket'),
      )) {
        return true;
      }
    }
    return false;
  }

  Future<bool> _hasActiveWebVpnSession() async {
    if (!_hasWebVpnTicketCookie()) return false;
    try {
      final probe = await net.get(
        'https://ehall.blcu.edu.cn/getLoginUser',
        followRedirects: false,
        headers: _authHeaders,
      );
      if (probe.statusCode >= 300 &&
          probe.statusCode < 400 &&
          probe.location != null) {
        final location = Uri.tryParse(probe.location!);
        if (location != null &&
            location.host.toLowerCase() == WebVpn.gatewayHost &&
            _isWebVpnLoginPath(location.path)) {
          return false;
        }
      }
      if (probe.statusCode == 200 &&
          probe.text().contains('/wengine-vpn/js/')) {
        return false;
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<String> _casTicketRedirect(String serviceUrl) async {
    final uri = _loginUriForService(serviceUrl);
    final response = await net.get(
      uri.toString(),
      followRedirects: false,
      headers: _authHeaders,
      bypassWebVpn: true,
    );
    if (response.statusCode >= 300 && response.statusCode < 400) {
      final location = response.location;
      if (location != null && location.isNotEmpty) {
        return Uri.parse(response.url).resolve(location).toString();
      }
    }
    if (response.text().contains('pwdFromId')) {
      throw AuthException('统一身份认证会话已失效，请重新登录。');
    }
    throw AuthException('获取统一身份认证票据失败，请稍后重试。');
  }

  Future<void> _bootstrapWebVpnFingerprint() async {
    await net.get(
      '$webVpnOrigin/login',
      followRedirects: false,
      headers: _authHeaders,
    );
    await net.get(
      '$webVpnOrigin/fingerprint',
      followRedirects: false,
      headers: _authHeaders,
    );
    // shortcut: the gateway accepts any non-empty fingerprint value; replace
    // this with a real visitor id if it starts validating fingerprints.
    await net.get(
      '$webVpnOrigin/set-fingerprint?fingerprint='
      'blcuone-${DateTime.now().millisecondsSinceEpoch}',
      followRedirects: false,
      headers: {..._authHeaders, 'Referer': '$webVpnOrigin/'},
    );
    await net.get(
      '$webVpnOrigin/login',
      followRedirects: false,
      headers: _authHeaders,
    );
  }

  /// Ensures the WEngine gateway session exists, reusing the persisted ticket
  /// and silently redeeming a fresh CAS ticket when it has expired.
  Future<void> ensureWebVpnSession() async {
    if (!net.webVpnEnabled) return;
    if (await _hasActiveWebVpnSession()) return;
    final ticketUrl = await _casTicketRedirect(webVpnLoginService);
    await _bootstrapWebVpnFingerprint();
    final response = await net.get(
      ticketUrl,
      followRedirects: true,
      headers: {..._authHeaders, 'Referer': '$webVpnOrigin/'},
    );
    if (_isWebVpnLoginUrl(response.url)) {
      throw AuthException('WebVPN 登录失败，请稍后重试。');
    }
  }

  /// Redeems a service ticket with the stored CASTGC. A failed redemption lands
  /// back on the login form, which must never be mistaken for real content.
  Future<NetResponse> ensureService(String serviceUrl) async {
    if (net.webVpnEnabled) {
      await ensureWebVpnSession();
    }
    final uri = _loginUriForService(serviceUrl);
    final response = await net.get(
      uri.toString(),
      followRedirects: true,
      headers: {..._authHeaders, 'Referer': '$authOrigin/'},
    );
    if (response.url.contains('authserver.blcu.edu.cn') &&
        response.text().contains('pwdFromId')) {
      throw AuthException('统一身份认证会话已失效，请重新登录。');
    }
    return response;
  }

  Future<void> logout() async {
    try {
      await net.get(
        '$authOrigin/authserver/logout',
        followRedirects: true,
      );
    } catch (_) {
      // Local session cleanup must still proceed when the server is offline.
    }
    net.clearCookies();
  }

  static String? _hiddenInputValue(String html, String id) {
    final inputPattern = RegExp(r'<input[^>]*>', caseSensitive: false);
    for (final match in inputPattern.allMatches(html)) {
      final tag = match.group(0) ?? '';
      final hasId = tag.contains('id="$id"') ||
          tag.contains("id='$id'") ||
          tag.contains('id=$id ') ||
          tag.contains('id=$id>');
      // Alternate login templates ship the same field without an id attribute.
      final hasName = tag.contains('name="$id"') ||
          tag.contains("name='$id'") ||
          tag.contains('name=$id ');
      if (!hasId && !hasName) continue;
      final value = RegExp(r'''value=["']([^"']*)["']''').firstMatch(tag) ??
          RegExp(r'''value=([^\s>]+)''').firstMatch(tag);
      return value?.group(1) ?? '';
    }
    return null;
  }

  static String? _extractLoginError(String html) {
    final tip = RegExp(
      r'''id=["']showErrorTip["'][^>]*>([\s\S]*?)</span>''',
      caseSensitive: false,
    ).firstMatch(html);
    if (tip != null) {
      final text = htmlToPlainText(tip.group(1) ?? '');
      if (text.isNotEmpty) return text;
    }
    final plain = htmlToPlainText(html);
    final match = RegExp(
      r'([^。；\n]{0,30}(?:用户名|密码|验证码|账号)[^。；\n]{0,40}(?:错误|不正确|有误|失败|锁定|过期)[^。；\n]{0,20})',
    ).firstMatch(plain);
    if (match != null) return match.group(1)?.trim();
    return null;
  }

  static String encodeFormBody(Map<String, String> fields) {
    return fields.entries
        .map((entry) =>
            '${Uri.encodeQueryComponent(entry.key)}=${Uri.encodeQueryComponent(entry.value)}')
        .join('&');
  }

  static String decodeUtf8(List<int> bytes) => utf8.decode(bytes, allowMalformed: true);
}
