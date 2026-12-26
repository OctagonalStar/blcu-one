import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import 'webvpn.dart';

class NetResponse {
  const NetResponse({
    required this.statusCode,
    required this.url,
    required this.headers,
    required this.bytes,
    required this.redirected,
  });

  final int statusCode;
  final String url;
  final Map<String, List<String>> headers;
  final Uint8List bytes;
  final bool redirected;

  String? header(String name) {
    final values = headers[name.toLowerCase()];
    if (values == null || values.isEmpty) return null;
    return values.first;
  }

  String? get location => header('location');

  String text([Encoding encoding = utf8]) {
    try {
      return encoding.decode(bytes);
    } catch (_) {
      return utf8.decode(bytes, allowMalformed: true);
    }
  }

  dynamic jsonValue() {
    final body = text();
    try {
      return jsonDecode(body);
    } catch (_) {
      return null;
    }
  }
}

class NetException implements Exception {
  NetException(this.message);

  final String message;

  @override
  String toString() => message;
}

class NetClient {
  NetClient({this.onCookiesChanged}) {
    _dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 20),
        sendTimeout: const Duration(seconds: 25),
        receiveTimeout: const Duration(seconds: 40),
        followRedirects: false,
        validateStatus: (_) => true,
        responseType: ResponseType.bytes,
        headers: const {
          'User-Agent': desktopUserAgent,
          'Accept':
              'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
          'Accept-Language': 'zh-CN,zh;q=0.9,en;q=0.6',
        },
      ),
    );
  }

  static const String desktopUserAgent =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36';

  late final Dio _dio;

  /// When true, campus hosts are transparently routed through the WebVPN
  /// gateway while callers keep using logical service URLs.
  bool webVpnEnabled = false;

  // A cookie is scoped by domain AND path, exactly like a browser: authserver
  // keeps CASTGC under /authserver and apps keeps SESSION under /qljfwapp, so a
  // clearing header on one path must never wipe the session on another.
  final Map<String, _Cookie> _cookies = {};
  void Function()? onCookiesChanged;

  Map<String, Map<String, String>> get cookieSnapshot {
    final snapshot = <String, Map<String, String>>{};
    for (final cookie in _cookies.values) {
      if (cookie.expired) continue;
      snapshot
          .putIfAbsent(cookie.domain, () => <String, String>{})[cookie.name] =
          cookie.value;
    }
    return snapshot;
  }

  String exportCookies() => jsonEncode([
        for (final cookie in _cookies.values)
          if (!cookie.expired) cookie.toJson(),
      ]);

  void importCookies(String? raw) {
    if (raw == null || raw.isEmpty) return;
    try {
      final decoded = jsonDecode(raw);
      _cookies.clear();
      if (decoded is List) {
        for (final item in decoded) {
          if (item is! Map) continue;
          final cookie = _Cookie.fromJson(Map<String, dynamic>.from(item));
          if (cookie != null) _cookies[cookie.key] = cookie;
        }
      } else if (decoded is Map) {
        // Legacy layout: {domain: {name: value}} without any path scoping.
        decoded.forEach((domain, cookies) {
          if (cookies is! Map) return;
          cookies.forEach((name, value) {
            if (name == null || value == null) return;
            final cookie = _Cookie(
              name.toString(),
              value.toString(),
              domain: domain.toString(),
              path: '/',
              hostOnly: true,
            );
            _cookies[cookie.key] = cookie;
          });
        });
      }
    } catch (_) {
      // Ignore malformed persisted cookie state.
    }
  }

  void clearCookies() {
    _cookies.clear();
    onCookiesChanged?.call();
  }

  void clearHostCookies(String host) {
    final before = _cookies.length;
    final target = host.toLowerCase();
    _cookies.removeWhere((_, cookie) => cookie.matchesDomain(target));
    if (_cookies.length != before) onCookiesChanged?.call();
  }

  String? cookieHeaderFor(Uri uri) {
    final host = uri.host.toLowerCase();
    final path = uri.path.isEmpty ? '/' : uri.path;
    final matched = _cookies.values
        .where((cookie) =>
            !cookie.expired &&
            cookie.matchesDomain(host) &&
            cookie.matchesPath(path))
        .toList()
      ..sort((a, b) {
        final byPath = b.path.length.compareTo(a.path.length);
        if (byPath != 0) return byPath;
        return (a.hostOnly ? 0 : 1).compareTo(b.hostOnly ? 0 : 1);
      });
    if (matched.isEmpty) return null;
    // Java containers treat `a=1; a=2` as a malformed header, so a name that
    // lives on several paths is only sent once, most specific path first.
    final seen = <String>{};
    final parts = <String>[];
    for (final cookie in matched) {
      if (!seen.add(cookie.name)) continue;
      parts.add('${cookie.name}=${cookie.value}');
    }
    return parts.isEmpty ? null : parts.join('; ');
  }

  /// Upstream proxies may fold several cookies into one header with commas,
  /// which would silently drop routing and signature cookies like
  /// `ngauth_sticky_route` or `PHPSESSID_NS_Sig`.
  static List<String> splitSetCookieHeader(String raw) {
    return raw
        .split(RegExp(r',(?=\s*[^;,=\s]+=)'))
        .map((part) => part.trim())
        .where((part) => part.isNotEmpty)
        .toList();
  }

  /// Applies `Set-Cookie` values for [uri]. Public so the path-scoping rules can
  /// be exercised directly in tests without a live server.
  void storeSetCookies(Uri uri, List<String> rawList) {
    if (rawList.isEmpty) return;
    var changed = false;
    final defaultPath = _defaultCookiePath(uri.path);
    for (final raw in rawList.expand(splitSetCookieHeader)) {
      final parts = raw.split(';');
      if (parts.isEmpty) continue;
      final first = parts.first.trim();
      final separator = first.indexOf('=');
      if (separator <= 0) continue;
      final name = first.substring(0, separator).trim();
      final value = first.substring(separator + 1).trim();
      var domain = uri.host.toLowerCase();
      var hostOnly = true;
      var path = defaultPath;
      DateTime? expires;
      for (final attribute in parts.skip(1)) {
        final attr = attribute.trim();
        final eq = attr.indexOf('=');
        final key =
            (eq <= 0 ? attr : attr.substring(0, eq)).trim().toLowerCase();
        final val = eq <= 0 ? '' : attr.substring(eq + 1).trim();
        if (key == 'domain' && val.isNotEmpty) {
          domain = val.toLowerCase().replaceFirst(RegExp(r'^\.'), '');
          hostOnly = false;
        } else if (key == 'path' && val.isNotEmpty) {
          path = val;
        } else if (key == 'max-age') {
          final seconds = int.tryParse(val);
          if (seconds != null) {
            expires = DateTime.now().add(Duration(seconds: seconds));
          }
        } else if (key == 'expires' && expires == null) {
          // School servers delete cookies with the Unix epoch date. Any other
          // timestamp is ignored so a skewed client clock cannot drop a login.
          final year = int.tryParse(
                RegExp(r'\b(\d{4})\b').firstMatch(val)?.group(1) ?? '',
              ) ??
              9999;
          if (year < DateTime.now().year) expires = DateTime(1970);
        }
      }
      final key = '$domain|$path|$name';
      final isDeletion =
          value.isEmpty || (expires != null && !expires.isAfter(DateTime.now()));
      if (isDeletion) {
        if (_cookies.remove(key) != null) changed = true;
        continue;
      }
      final existing = _cookies[key];
      if (existing == null || existing.value != value) {
        _cookies[key] = _Cookie(
          name,
          value,
          domain: domain,
          path: path,
          hostOnly: hostOnly,
          expires: expires,
        );
        changed = true;
      }
    }
    if (changed) onCookiesChanged?.call();
  }

  /// RFC 6265 default-path: the request path up to, but excluding, the last
  /// slash, so `/getLoginUser` scopes its cookies to the site root.
  static String _defaultCookiePath(String requestPath) {
    if (requestPath.isEmpty || !requestPath.startsWith('/')) return '/';
    final index = requestPath.lastIndexOf('/');
    return index <= 0 ? '/' : requestPath.substring(0, index);
  }

  Future<NetResponse> request(
    String method,
    String url, {
    Map<String, String>? headers,
    String? formBody,
    String? jsonBody,
    bool followRedirects = true,
    int maxRedirects = 12,
    String? contentType,
    bool bypassWebVpn = false,
    Duration? timeout,
  }) async {
    final requestHeaders = <String, dynamic>{...?headers};
    var currentUri = WebVpn.normalizeInput(Uri.parse(url));
    var currentMethod = method.toUpperCase();
    var currentBody = formBody ?? jsonBody;
    if (contentType != null) {
      requestHeaders['Content-Type'] = contentType;
    } else if (jsonBody != null) {
      requestHeaders['Content-Type'] = 'application/json; charset=utf-8';
    } else if (formBody != null) {
      requestHeaders['Content-Type'] =
          'application/x-www-form-urlencoded; charset=UTF-8';
    }

    try {
      for (var hop = 0; hop <= maxRedirects; hop++) {
        final logicalUri = currentUri;
        final transportUri = webVpnEnabled && !bypassWebVpn
            ? WebVpn.encodeUri(logicalUri)
            : logicalUri;
        final headersForHop = Map<String, dynamic>.from(requestHeaders);
        final cookie = cookieHeaderFor(transportUri);
        if (cookie != null) headersForHop['Cookie'] = cookie;
        final response = await _dio.request<List<int>>(
          transportUri.toString(),
          data: currentBody,
          options: Options(
            method: currentMethod,
            headers: headersForHop,
            responseType: ResponseType.bytes,
            followRedirects: false,
            validateStatus: (_) => true,
            connectTimeout: timeout,
            sendTimeout: timeout,
            receiveTimeout: timeout,
          ),
        );
        storeSetCookies(
          transportUri,
          response.headers['set-cookie'] ?? const <String>[],
        );
        final rawLocation = response.headers.value('location');
        final location = rawLocation == null || rawLocation.isEmpty
            ? null
            : WebVpn.resolveLocation(transportUri, rawLocation);
        var responseHeaders = response.headers.map;
        if (location != null) {
          responseHeaders = Map<String, List<String>>.from(responseHeaders);
          responseHeaders['location'] = [location];
        }
        final status = response.statusCode ?? 0;
        final isRedirect = status >= 300 && status < 400;
        if (!followRedirects || !isRedirect || location == null) {
          return NetResponse(
            statusCode: status,
            url: logicalUri.toString(),
            headers: responseHeaders,
            bytes: Uint8List.fromList(response.data ?? const <int>[]),
            redirected: hop > 0,
          );
        }
        final next = Uri.parse(location);
        if (currentMethod != 'GET' && currentMethod != 'HEAD') {
          if (status == 301 || status == 302 || status == 303) {
            currentMethod = 'GET';
            currentBody = null;
            requestHeaders.remove('Content-Type');
          }
        }
        currentUri = next;
      }
      throw NetException('网络请求重定向次数过多。');
    } on NetException {
      rethrow;
    } on DioException catch (error) {
      final message = _describeDioError(error);
      throw NetException(message);
    } catch (error) {
      throw NetException('网络请求失败：$error');
    }
  }

  String _describeDioError(DioException error) {
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return '连接超时，请检查网络后重试。';
      case DioExceptionType.connectionError:
        return '无法连接到服务器，请检查网络连接。';
      case DioExceptionType.badCertificate:
        return '服务器证书校验失败。';
      case DioExceptionType.cancel:
        return '请求已取消。';
      case DioExceptionType.badResponse:
        return '服务器返回异常状态：${error.response?.statusCode ?? '未知'}';
      case DioExceptionType.unknown:
        return '网络请求失败：${error.message ?? '未知错误'}';
      default:
        return '网络请求失败，请稍后重试。';
    }
  }

  Future<NetResponse> get(
    String url, {
    Map<String, String>? headers,
    bool followRedirects = true,
    bool bypassWebVpn = false,
    Duration? timeout,
  }) {
    return request(
      'GET',
      url,
      headers: headers,
      followRedirects: followRedirects,
      bypassWebVpn: bypassWebVpn,
      timeout: timeout,
    );
  }

  Future<NetResponse> post(
    String url, {
    Map<String, String>? headers,
    Map<String, String>? form,
    String? rawForm,
    Object? json,
    bool followRedirects = true,
    bool bypassWebVpn = false,
    Duration? timeout,
  }) {
    if (json != null) {
      return request(
        'POST',
        url,
        headers: headers,
        jsonBody: jsonEncode(json),
        followRedirects: followRedirects,
        bypassWebVpn: bypassWebVpn,
        timeout: timeout,
      );
    }
    return request(
      'POST',
      url,
      headers: headers,
      formBody: rawForm ?? encodeForm(form ?? const {}),
      followRedirects: followRedirects,
      bypassWebVpn: bypassWebVpn,
      timeout: timeout,
    );
  }

  static String encodeForm(Map<String, String> fields) {
    return fields.entries
        .map(
          (entry) =>
              '${Uri.encodeQueryComponent(entry.key)}=${Uri.encodeQueryComponent(entry.value)}',
        )
        .join('&');
  }
}

class _Cookie {
  _Cookie(
    this.name,
    this.value, {
    required this.domain,
    required this.path,
    required this.hostOnly,
    this.expires,
  });

  final String name;
  String value;
  final String domain;
  final String path;
  final bool hostOnly;
  final DateTime? expires;

  String get key => '$domain|$path|$name';

  bool get expired => expires != null && !expires!.isAfter(DateTime.now());

  bool matchesDomain(String host) => hostOnly
      ? host == domain
      : host == domain || host.endsWith('.$domain');

  bool matchesPath(String requestPath) {
    if (requestPath == path) return true;
    if (!requestPath.startsWith(path)) return false;
    return path.endsWith('/') || requestPath[path.length] == '/';
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'value': value,
        'domain': domain,
        'path': path,
        'hostOnly': hostOnly,
        'expires': expires?.millisecondsSinceEpoch,
      };

  static _Cookie? fromJson(Map<String, dynamic> map) {
    final name = map['name']?.toString() ?? '';
    final domain = map['domain']?.toString() ?? '';
    if (name.isEmpty || domain.isEmpty) return null;
    final rawPath = map['path']?.toString() ?? '';
    final rawExpires = map['expires'];
    return _Cookie(
      name,
      map['value']?.toString() ?? '',
      domain: domain,
      path: rawPath.isEmpty ? '/' : rawPath,
      hostOnly: map['hostOnly'] != false,
      expires: rawExpires is int
          ? DateTime.fromMillisecondsSinceEpoch(rawExpires)
          : null,
    );
  }
}
