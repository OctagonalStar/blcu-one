import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:blcu_one/services/captcha_solver.dart';
import 'package:encrypt/encrypt.dart' as enc;
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('solves the Wisedu slider captcha with weighted correlation', () {
    final big = base64Encode(File('test/fixtures/captcha_big.jpg').readAsBytesSync());
    final small =
        base64Encode(File('test/fixtures/captcha_small.png').readAsBytesSync());

    final solution = CaptchaSolver.solve(
      bigImageBase64: big,
      smallImageBase64: small,
    );

    expect(solution.moveLength, 174);
    expect(solution.correlation, closeTo(0.9577, 0.002));
    expect(solution.x, 371);
    expect(solution.key.length, 16);
  });

  test('generates realistic slider tracks', () {
    final rng = Random(7);
    final tracks = CaptchaSolver.buildTracks(150, random: rng);
    expect(tracks.length, 62);
    expect(tracks.first, {'a': 0, 'b': 0, 'c': 0});
    expect(tracks.last['a'], 150);
    expect(tracks.last['b'], anyOf(0, 1));
    expect(CaptchaSolver.totalTrackDuration(tracks), greaterThan(1200));

    var previous = 0;
    for (final track in tracks.skip(1)) {
      expect(track['a']!, greaterThanOrEqualTo(previous));
      expect(track['c']!, greaterThan(0));
      previous = track['a']!;
    }

    final payload = jsonDecode(
      CaptchaSolver.buildSliderPayload(moveLength: 150, tracks: tracks),
    ) as Map<String, dynamic>;
    expect(payload['canvasLength'], 280);
    expect(payload['moveLength'], 150);
    expect((payload['tracks'] as List).length, 62);
  });

  test('encryptAes uses the 64-character prefix and AES-128-CBC', () {
    const key = '0123456789abcdef';
    final cipher = CaptchaSolver.encryptAes(
      'password',
      key,
      random: Random(42),
    );
    final decrypter = enc.Encrypter(
      enc.AES(
        enc.Key.fromUtf8(key),
        mode: enc.AESMode.cbc,
        padding: 'PKCS7',
      ),
    );
    final plain = decrypter.decrypt(
      enc.Encrypted.fromBase64(cipher),
      iv: enc.IV.fromUtf8(key),
    );
    expect(plain.length, 64 + 'password'.length);
    expect(plain.endsWith('password'), isTrue);
    final prefix = plain.substring(0, 64);
    expect(
      RegExp(r'^[ABCDEFGHJKMNPQRSTWXYZabcdefhijkmnprstwxyz2345678]{64}$')
          .hasMatch(prefix),
      isTrue,
    );
  });
}
