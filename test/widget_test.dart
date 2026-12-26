import 'package:blcu_one/screens/login_screen.dart';
import 'package:blcu_one/screens/more_screen.dart';
import 'package:blcu_one/state/app_state.dart';
import 'package:blcu_one/theme/app_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('login screen renders the unified authentication form', (
    tester,
  ) async {
    final state = AppState();
    addTearDown(state.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: LoginScreen(state: state),
      ),
    );

    expect(find.text('统一身份认证登录'), findsOneWidget);
    expect(find.text('学号 / 工号'), findsOneWidget);
    expect(find.text('密码'), findsOneWidget);
    expect(find.text('登录'), findsOneWidget);
    expect(find.textContaining('没有任何关系'), findsOneWidget);
  });

  testWidgets('login screen renders correctly in dark mode', (tester) async {
    final state = AppState();
    addTearDown(state.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: ThemeMode.dark,
        home: Builder(
          builder: (context) {
            return LoginScreen(state: state);
          },
        ),
      ),
    );

    final context = tester.element(find.byType(LoginScreen));
    expect(Theme.of(context).brightness, Brightness.dark);
    expect(Theme.of(context).scaffoldBackgroundColor, AppPalette.dark.background);
    expect(find.text('统一身份认证登录'), findsOneWidget);
    expect(find.textContaining('没有任何关系'), findsOneWidget);
  });

  test('theme mode notifier updates and is persisted when possible', () async {
    final state = AppState();
    addTearDown(state.dispose);
    expect(state.themeMode.value, ThemeMode.system);
    await state.setThemeMode(ThemeMode.dark);
    expect(state.themeMode.value, ThemeMode.dark);
    await state.setThemeMode(ThemeMode.light);
    expect(state.themeMode.value, ThemeMode.light);
  });

  testWidgets('appearance control switches between light and dark themes', (
    tester,
  ) async {
    final state = AppState();
    addTearDown(state.dispose);

    await tester.pumpWidget(
      ValueListenableBuilder<ThemeMode>(
        valueListenable: state.themeMode,
        builder: (context, mode, _) {
          return MaterialApp(
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: mode,
            home: Scaffold(body: MoreScreen(state: state)),
          );
        },
      ),
    );

    final context = tester.element(find.byType(MoreScreen));
    expect(Theme.of(context).brightness, Brightness.light);

    await tester.tap(find.text('深色'));
    await tester.pumpAndSettle();

    expect(state.themeMode.value, ThemeMode.dark);
    expect(Theme.of(context).brightness, Brightness.dark);

    await tester.tap(find.text('浅色'));
    await tester.pumpAndSettle();
    expect(state.themeMode.value, ThemeMode.light);
    expect(Theme.of(context).brightness, Brightness.light);
  });

  testWidgets('more screen shows the WebVPN access setting', (tester) async {
    final state = AppState();
    addTearDown(state.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(body: MoreScreen(state: state)),
      ),
    );

    expect(find.text('校园网访问'), findsOneWidget);
    expect(find.text('当前直连校园网'), findsOneWidget);
    final toggle = tester.widget<Switch>(find.byType(Switch));
    expect(toggle.value, isFalse);
  });
}
