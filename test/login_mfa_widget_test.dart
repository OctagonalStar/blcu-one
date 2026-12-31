import 'package:blcu_one/screens/login_screen.dart';
import 'package:blcu_one/services/auth_service.dart';
import 'package:blcu_one/state/app_state.dart';
import 'package:blcu_one/theme/app_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeAppState extends AppState {
  _FakeAppState({required this.challenge});

  final AuthMfaChallenge challenge;
  String? sentType;
  String? verifiedCode;
  String? verifiedType;
  bool? verifiedTrust;

  @override
  Future<void> login(String username, String password) async {
    mfaChallenge = challenge;
    notifyListeners();
  }

  @override
  Future<String> sendMfaCode(String type) async {
    sentType = type;
    return '验证码已发送至 139****4823';
  }

  @override
  Future<void> verifyMfa(
    String code, {
    required String type,
    bool trustDevice = false,
  }) async {
    verifiedCode = code;
    verifiedType = type;
    verifiedTrust = trustDevice;
    mfaChallenge = null;
    notifyListeners();
  }

  @override
  void cancelMfa() {
    mfaChallenge = null;
    notifyListeners();
  }
}

void main() {
  testWidgets('login screen handles the secondary verification flow', (
    tester,
  ) async {
    final state = _FakeAppState(
      challenge: const AuthMfaChallenge(
        service: 'https://ehall.blcu.edu.cn/login',
        userId: '202511590202',
        defaultType: '4',
        methods: [
          AuthMfaMethod(type: '4', name: '微信企业号/企业微信验证码'),
          AuthMfaMethod(type: '3', name: '短信验证码'),
        ],
        isMultifactor: true,
        allowTrustDevice: true,
      ),
    );
    addTearDown(state.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: LoginScreen(state: state),
      ),
    );

    await tester.enterText(find.byType(TextField).at(0), '202511590202');
    await tester.enterText(find.byType(TextField).at(1), 'secret');
    await tester.tap(find.text('登录'));
    await tester.pumpAndSettle();

    expect(find.text('二次身份验证'), findsOneWidget);
    expect(find.text('微信企业号/企业微信验证码'), findsOneWidget);
    await tester.tap(find.text('短信验证码'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('获取验证码'));
    await tester.pumpAndSettle();

    expect(state.sentType, '3');
    expect(find.text('验证码已发送至 139****4823'), findsOneWidget);

    await tester.enterText(find.byType(TextField).last, '123456');
    await tester.ensureVisible(find.text('验证并登录'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('验证并登录'));
    await tester.pumpAndSettle();

    expect(state.verifiedCode, '123456');
    expect(state.verifiedType, '3');
    expect(state.verifiedTrust, isFalse);
  });
}
