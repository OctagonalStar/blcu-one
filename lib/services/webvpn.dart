import 'dart:convert';
import 'dart:typed_data';

import 'package:pointycastle/export.dart';

/// URL codec and transparent routing helpers for the WEngine WebVPN gateway.
class WebVpn {
  static const String gatewayOrigin = 'https://vpn.blcu.edu.cn';
  static const String gatewayHost = 'vpn.blcu.edu.cn';

  // WEngine derives the host key from the fixed passphrase and uses the same
  // bytes as AES-128-CFB key and IV; the hex key itself prefixes every host.
  static const String _keyHex = '77726476706e69737468656265737421';
  static final Uint8List _key = Uint8List.fromList(
    utf8.encode('wrdvpnisthebest!'),
  );

  static final RegExp _proxyPath = RegExp(
    r'^/(https?)(?:-(\d+))?/([0-9a-fA-F]+)(/.*)?$',
  );

  static bool shouldProxyHost(String host) {
    final normalized = host.toLowerCase();
    if (normalized.isEmpty) return false;
    if (normalized == gatewayHost) return false;
    if (normalized == 'authserver.blcu.edu.cn') return false;
    return normalized == 'blcu.edu.cn' || normalized.endsWith('.blcu.edu.cn');
  }

  static String encodeHost(String host) {
    final encrypted = _cfb(utf8.encode(host.toLowerCase()), encrypt: true);
    return '$_keyHex${_toHex(encrypted)}';
  }

  static String? decodeHost(String encoded) {
    if (!encoded.startsWith(_keyHex) || encoded.length <= _keyHex.length) {
      return null;
    }
    final hex = encoded.substring(_keyHex.length);
    if (hex.length.isOdd) return null;
    try {
      final plain = _cfb(_fromHex(hex), encrypt: false);
      final host = utf8.decode(plain).trim();
      return host.isEmpty ? null : host;
    } catch (_) {
      return null;
    }
  }

  static Uri encodeUri(Uri logical) {
    if (!shouldProxyHost(logical.host)) return logical;
    final scheme = logical.scheme.toLowerCase();
    if (scheme != 'http' && scheme != 'https') return logical;
    final defaultPort = scheme == 'https' ? 443 : 80;
    final portPart = logical.hasPort && logical.port != defaultPort
        ? '-${logical.port}'
        : '';
    final path = logical.path.isEmpty ? '/' : logical.path;
    final query = logical.hasQuery ? '?${logical.query}' : '';
    final fragment = logical.hasFragment ? '#${logical.fragment}' : '';
    return Uri.parse(
      '$gatewayOrigin/$scheme$portPart/${encodeHost(logical.host)}$path'
      '$query$fragment',
    );
  }

  /// Returns the logical URL when [uri] points at the WebVPN gateway, or null
  /// when it is already a logical (or non-proxied gateway) URL.
  static Uri? unwrap(Uri uri) {
    if (uri.host.toLowerCase() != gatewayHost) return null;
    final match = _proxyPath.firstMatch(uri.path);
    if (match == null) return null;
    final scheme = match.group(1)!.toLowerCase();
    final port = int.tryParse(match.group(2) ?? '');
    final host = decodeHost(match.group(3)!);
    if (host == null) return null;
    final rest = match.group(4) ?? '/';
    final defaultPort = scheme == 'https' ? 443 : 80;
    final portPart = port != null && port != defaultPort ? ':$port' : '';
    final query = uri.hasQuery ? '?${uri.query}' : '';
    final fragment = uri.hasFragment ? '#${uri.fragment}' : '';
    return Uri.tryParse('$scheme://$host$portPart$rest$query$fragment');
  }

  static Uri normalizeInput(Uri uri) => unwrap(uri) ?? uri;

  /// Resolves a raw `Location` header the same way a browser on [transportUri]
  /// would, then strips the VPN prefix so callers see logical service URLs.
  static String resolveLocation(Uri transportUri, String location) {
    final resolved = transportUri.resolve(location);
    return (unwrap(resolved) ?? resolved).toString();
  }

  static String _toHex(List<int> bytes) {
    final buffer = StringBuffer();
    for (final byte in bytes) {
      buffer.write(byte.toRadixString(16).padLeft(2, '0'));
    }
    return buffer.toString();
  }

  static Uint8List _fromHex(String hex) {
    final result = Uint8List(hex.length ~/ 2);
    for (var i = 0; i < result.length; i++) {
      result[i] = int.parse(hex.substring(i * 2, i * 2 + 2), radix: 16);
    }
    return result;
  }

  /// AES-128-CFB with a 128-bit segment size, encrypting full blocks and XORing
  /// the final partial block with the next keystream block (no padding).
  static Uint8List _cfb(List<int> input, {required bool encrypt}) {
    final aes = AESEngine()..init(true, KeyParameter(_key));
    final iv = Uint8List.fromList(_key);
    final output = Uint8List(input.length);
    final keystream = Uint8List(16);
    for (var offset = 0; offset < input.length; offset += 16) {
      aes.processBlock(iv, 0, keystream, 0);
      final remaining = input.length - offset;
      final count = remaining < 16 ? remaining : 16;
      for (var i = 0; i < count; i++) {
        output[offset + i] = input[offset + i] ^ keystream[i];
      }
      if (count == 16) {
        final feedback = encrypt ? output : input;
        iv.setRange(0, 16, feedback, offset);
      }
    }
    return output;
  }
}
