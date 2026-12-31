import 'package:blcu_one/services/auth_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parses secondary verification methods from the reAuth page', () {
    const html = '''
<script>
  var reAuthParams = {
    "isSleepAccount": "0",
    "reAuthType": "4",
    "isMultifactor": "true",
    "service": "https://ehall.blcu.edu.cn/login",
    "reAuthUserId": "202511590202"
  };
</script>
<div class="reauth-tab-item reauth-tab-active"
     id="tab_4" data-type="4" data-name="微信企业号/企业微信验证码"></div>
<div class="reauth-tab-item" id="tab_3" data-type="3" data-name="短信验证码"></div>
''';
    final challenge = AuthService.parseMfaChallenge(html);

    expect(challenge, isNotNull);
    expect(challenge!.service, 'https://ehall.blcu.edu.cn/login');
    expect(challenge.userId, '202511590202');
    expect(challenge.defaultType, '4');
    expect(challenge.allowTrustDevice, isTrue);
    expect(challenge.isMultifactor, isTrue);
    expect(challenge.methods.map((method) => method.type), ['4', '3']);
    expect(challenge.methods.last.name, '短信验证码');
  });

  test('falls back to default type when tab markup is absent', () {
    const html =
        '<script>var reAuthParams = {"reAuthType":"3","isSleepAccount":"1"};</script>';
    final challenge = AuthService.parseMfaChallenge(html);

    expect(challenge, isNotNull);
    expect(challenge!.defaultType, '3');
    expect(challenge.methods.single.name, '短信验证码');
    expect(challenge.allowTrustDevice, isFalse);
  });

  test('rejects pages without supported methods', () {
    const html = '''
<script>var reAuthParams = {"reAuthType":"24","isMultifactor":"true"};</script>
<div class="reauth-tab-item" data-type="24" data-name="人脸识别"></div>
''';

    expect(AuthService.parseMfaChallenge(html), isNull);
  });
}
