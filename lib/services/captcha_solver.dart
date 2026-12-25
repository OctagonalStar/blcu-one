import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:encrypt/encrypt.dart' as enc;
import 'package:image/image.dart' as img;

class CaptchaSolution {
  const CaptchaSolution({
    required this.moveLength,
    required this.correlation,
    required this.x,
    required this.key,
  });

  final int moveLength;
  final double correlation;
  final int x;
  final String key;
}

class CaptchaSolver {
  static const String _randomChars =
      'ABCDEFGHJKMNPQRSTWXYZabcdefhijkmnprstwxyz2345678';
  static const int _trackSteps = 60;

  static Uint8List _decodeBase64Image(String data) {
    final payload = data.contains(',') ? data.split(',').last : data;
    return base64Decode(payload);
  }

  /// Solves the Wisedu slider puzzle by locating the piece position with
  /// alpha-weighted normalized cross correlation.
  static CaptchaSolution solve({
    required String bigImageBase64,
    required String smallImageBase64,
    int canvasWidth = 280,
  }) {
    final smallBytes = _decodeBase64Image(smallImageBase64);
    if (smallBytes.length < 16) {
      throw StateError('Invalid slider captcha image.');
    }
    final key = latin1.decode(smallBytes.sublist(smallBytes.length - 16));

    final big = img.decodeImage(_decodeBase64Image(bigImageBase64));
    final small = img.decodeImage(smallBytes);
    if (big == null || small == null) {
      throw StateError('Unable to decode slider captcha images.');
    }

    final bigWidth = big.width;
    final bigHeight = big.height;
    final smallWidth = small.width;
    final smallHeight = small.height;

    final luminance = Float64List(bigWidth * bigHeight);
    for (var y = 0; y < bigHeight; y++) {
      for (var x = 0; x < bigWidth; x++) {
        final pixel = big.getPixel(x, y);
        luminance[y * bigWidth + x] = 0.299 * pixel.r +
            0.587 * pixel.g +
            0.114 * pixel.b;
      }
    }

    final maxBoundX = min(smallWidth, bigWidth);
    final maxBoundY = min(smallHeight, bigHeight);
    var x0 = maxBoundX;
    var x1 = -1;
    var y0 = maxBoundY;
    var y1 = -1;

    final weights = Float64List(smallWidth * smallHeight);
    final gray = Float64List(smallWidth * smallHeight);
    for (var y = 0; y < maxBoundY; y++) {
      for (var x = 0; x < maxBoundX; x++) {
        final pixel = small.getPixel(x, y);
        final alpha = pixel.a / 255.0;
        final index = y * smallWidth + x;
        weights[index] = alpha;
        gray[index] = (pixel.r + pixel.g + pixel.b) / 3.0;
        if (alpha > 0.3) {
          if (x < x0) x0 = x;
          if (x > x1) x1 = x;
          if (y < y0) y0 = y;
          if (y > y1) y1 = y;
        }
      }
    }
    if (x1 < x0 || y1 < y0) {
      throw StateError('Slider captcha piece is empty.');
    }

    final boxWidth = x1 - x0 + 1;
    final boxHeight = y1 - y0 + 1;

    final offsets = <int>[];
    final templateWeights = <double>[];
    final templateValues = <double>[];
    var weightSum = 0.0;
    var weightedTemplateSum = 0.0;
    for (var dy = 0; dy < boxHeight; dy++) {
      for (var dx = 0; dx < boxWidth; dx++) {
        final index = (y0 + dy) * smallWidth + (x0 + dx);
        final w = weights[index];
        if (w <= 0) continue;
        final value = gray[index];
        offsets.add(dy * bigWidth + dx);
        templateWeights.add(w);
        templateValues.add(value);
        weightSum += w;
        weightedTemplateSum += value * w;
      }
    }
    if (weightSum <= 0) {
      throw StateError('Slider captcha template is empty.');
    }
    final templateMean = weightedTemplateSum / weightSum;
    var templateVariance = 0.0;
    for (var i = 0; i < templateValues.length; i++) {
      final delta = templateValues[i] - templateMean;
      templateVariance += delta * delta * templateWeights[i];
    }
    if (templateVariance <= 0) {
      throw StateError('Slider captcha template has no contrast.');
    }

    final maxX = bigWidth - boxWidth;
    var bestCorrelation = -2.0;
    var bestX = 0;
    for (var candidate = 0; candidate <= maxX; candidate++) {
      var weightedRegionSum = 0.0;
      final baseIndex = y0 * bigWidth + candidate + x0;
      for (var i = 0; i < offsets.length; i++) {
        weightedRegionSum +=
            luminance[baseIndex + offsets[i]] * templateWeights[i];
      }
      final regionMean = weightedRegionSum / weightSum;
      var regionVariance = 0.0;
      var covariance = 0.0;
      for (var i = 0; i < offsets.length; i++) {
        final deltaRegion =
            luminance[baseIndex + offsets[i]] - regionMean;
        final weight = templateWeights[i];
        regionVariance += deltaRegion * deltaRegion * weight;
        covariance +=
            (templateValues[i] - templateMean) * deltaRegion * weight;
      }
      final denominator = sqrt(templateVariance * regionVariance + 1e-9);
      final correlation = covariance / denominator;
      if (correlation > bestCorrelation) {
        bestCorrelation = correlation;
        bestX = candidate;
      }
    }

    final scale = (canvasWidth - 2) / bigWidth;
    final moveLength = (bestX * scale - x0 * scale).round();
    return CaptchaSolution(
      moveLength: max(0, moveLength),
      correlation: bestCorrelation,
      x: bestX,
      key: key,
    );
  }

  static String randomChars(int length, {Random? random}) {
    final rng = random ?? Random.secure();
    final buffer = StringBuffer();
    for (var i = 0; i < length; i++) {
      buffer.write(_randomChars[rng.nextInt(_randomChars.length)]);
    }
    return buffer.toString();
  }

  /// AES-128-CBC with PKCS7 padding, base64 output, matching Wisedu CAS.
  static String encryptAes(String plainText, String key, {Random? random}) {
    final keyBytes = utf8.encode(key);
    if (keyBytes.length != 16) {
      throw ArgumentError('AES key must be 16 bytes.');
    }
    final prefix = randomChars(64, random: random);
    final encrypter = enc.Encrypter(
      enc.AES(
        enc.Key(keyBytes),
        mode: enc.AESMode.cbc,
        padding: 'PKCS7',
      ),
    );
    return encrypter.encrypt(prefix + plainText, iv: enc.IV(keyBytes)).base64;
  }

  static List<Map<String, int>> buildTracks(
    int moveLength, {
    Random? random,
  }) {
    final rng = random ?? Random.secure();
    final tracks = <Map<String, int>>[
      {'a': 0, 'b': 0, 'c': 0},
    ];
    var y = 0;
    for (var i = 1; i <= _trackSteps; i++) {
      final a = (moveLength * i / _trackSteps).round();
      if (rng.nextDouble() < 0.14) {
        y = 1 - y;
      }
      tracks.add({
        'a': a,
        'b': y,
        'c': 21 + rng.nextInt(18),
      });
    }
    tracks.add({
      'a': moveLength,
      'b': y,
      'c': 8 + rng.nextInt(11),
    });
    return tracks;
  }

  static int totalTrackDuration(List<Map<String, int>> tracks) {
    return tracks.fold<int>(0, (sum, track) => sum + (track['c'] ?? 0));
  }

  static String buildSliderPayload({
    required int moveLength,
    required List<Map<String, int>> tracks,
    int canvasWidth = 280,
  }) {
    return jsonEncode({
      'canvasLength': canvasWidth,
      'moveLength': moveLength,
      'tracks': tracks,
    });
  }
}
