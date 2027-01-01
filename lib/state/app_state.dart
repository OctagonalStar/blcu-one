import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_icon_style.dart';
import '../services/auth_service.dart';
import '../services/ehall_api.dart';
import '../services/jwxt_api.dart';
import '../services/launcher_icon_service.dart';
import '../services/library_service.dart';
import '../services/net_client.dart';
import '../services/tyjx_service.dart';

class AppState extends ChangeNotifier {
  AppState() {
    net = NetClient();
    auth = AuthService(net);
    ehall = EhallApi(net: net, auth: auth);
    jwxt = JwxtApi(net: net, auth: auth);
    tyjx = TyjxService(net: net, auth: auth);
    library = LibraryService(net: net);
  }

  static const String _cookieStorageKey = 'blcu_one_cookie_jar_v1';
  static const String _themeStorageKey = 'blcu_one_theme_mode_v1';
  static const String _forceWebVpnStorageKey = 'blcu_one_force_webvpn_v1';
  static const String _iconStyleStorageKey = 'blcu_one_icon_style_v1';

  static const int sectionHome = 0;
  static const int sectionNotices = 1;
  static const int sectionHall = 2;
  static const int sectionAcademic = 3;
  static const int sectionData = 4;
  static const int sectionCalendar = 5;
  static const int sectionSports = 6;
  static const int sectionAbout = 7;
  static const int sectionMore = 8;
  static const int sectionLibrary = 9;
  static const int sectionHub = 10;

  late final NetClient net;
  late AuthService auth;
  late EhallApi ehall;
  late JwxtApi jwxt;
  late TyjxService tyjx;
  late LibraryService library;

  final ValueNotifier<ThemeMode> themeMode = ValueNotifier(ThemeMode.system);
  final ValueNotifier<AppIconStyle> iconStyle = ValueNotifier(
    AppIconStyle.primary,
  );
  SharedPreferences? _prefs;
  Timer? _cookieSaveTimer;

  bool initializing = true;
  bool loggedIn = false;
  bool loginBusy = false;
  AuthMfaChallenge? mfaChallenge;
  bool _forceWebVpn = false;
  bool get forceWebVpn => _forceWebVpn;
  bool webVpnActive = false;
  EhallUser? user;
  int section = sectionHome;
  String? startupError;

  void _recreateServices() {
    jwxt = JwxtApi(net: net, auth: auth);
    tyjx = TyjxService(net: net, auth: auth);
    library = LibraryService(net: net);
  }

  Future<bool> _canReachEhallDirect() async {
    try {
      await net.get(
        'https://ehall.blcu.edu.cn/getLoginUser',
        headers: const {'Accept': 'application/json,text/plain,*/*'},
        followRedirects: false,
        bypassWebVpn: true,
        timeout: const Duration(seconds: 5),
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> initialize() async {
    try {
      _prefs = await SharedPreferences.getInstance();
      final storedTheme = _prefs?.getString(_themeStorageKey);
      if (storedTheme != null) {
        themeMode.value = ThemeMode.values.firstWhere(
          (mode) => mode.name == storedTheme,
          orElse: () => ThemeMode.system,
        );
      }
      final storedIconStyle = _prefs?.getString(_iconStyleStorageKey);
      if (storedIconStyle != null) {
        iconStyle.value = AppIconStyle.values.firstWhere(
          (style) => style.name == storedIconStyle,
          orElse: () => AppIconStyle.primary,
        );
      }
      unawaited(LauncherIconService.apply(iconStyle.value));
      _forceWebVpn = _prefs?.getBool(_forceWebVpnStorageKey) ?? false;
      final storedCookies = _prefs?.getString(_cookieStorageKey);
      if (storedCookies != null && storedCookies.isNotEmpty) {
        net.importCookies(storedCookies);
      }
      net.onCookiesChanged = _scheduleCookiePersist;
      webVpnActive = _forceWebVpn || !(await _canReachEhallDirect());
      net.webVpnEnabled = webVpnActive;
      _recreateServices();

      EhallUser? current;
      if (webVpnActive) {
        if (net.cookieSnapshot.isNotEmpty) {
          try {
            await auth.ensureWebVpnSession();
            current = await ehall.currentUser();
          } catch (_) {
            current = null;
          }
        }
      } else {
        current = await ehall.currentUser();
      }
      if (current == null && net.cookieSnapshot.isNotEmpty) {
        try {
          await auth.ensureService(AuthService.ehallLoginService);
          current = await ehall.currentUser();
        } catch (_) {
          current = null;
        }
      }
      if (current != null) {
        user = current;
        loggedIn = true;
      } else if (net.cookieSnapshot.isNotEmpty) {
        // An expired portal cookie must not discard a still valid CAS ticket,
        // otherwise the user is forced through a full password login again.
        final hasCasSession = net.cookieSnapshot.keys
            .any((host) => host.contains('authserver'));
        if (hasCasSession) {
          net.clearHostCookies('ehall.blcu.edu.cn');
        } else {
          net.clearCookies();
          await _prefs?.remove(_cookieStorageKey);
        }
      }
    } catch (error) {
      startupError = error.toString();
      loggedIn = false;
    } finally {
      initializing = false;
      notifyListeners();
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (themeMode.value == mode) return;
    themeMode.value = mode;
    try {
      await _prefs?.setString(_themeStorageKey, mode.name);
    } catch (_) {
      // Theme persistence is best-effort; the current choice still applies.
    }
  }

  Future<void> setIconStyle(AppIconStyle style) async {
    if (iconStyle.value == style) return;
    iconStyle.value = style;
    notifyListeners();
    try {
      await _prefs?.setString(_iconStyleStorageKey, style.name);
    } catch (_) {
      // Icon style persistence is best-effort; the current choice still applies.
    }
    await LauncherIconService.apply(style);
  }

  Future<void> setForceWebVpn(bool enabled) async {
    if (loginBusy || _forceWebVpn == enabled) return;
    loginBusy = true;
    notifyListeners();
    try {
      _forceWebVpn = enabled;
      try {
        await _prefs?.setBool(_forceWebVpnStorageKey, enabled);
      } catch (_) {
        // Setting persistence is best-effort; the current choice still applies.
      }
      final nextActive = enabled ? true : !(await _canReachEhallDirect());
      final modeChanged = nextActive != webVpnActive;
      webVpnActive = nextActive;
      net.webVpnEnabled = nextActive;
      if (modeChanged && loggedIn) {
        await _reestablishSession();
      }
    } finally {
      loginBusy = false;
      notifyListeners();
    }
  }

  Future<void> _reestablishSession() async {
    if (webVpnActive) {
      await auth.ensureWebVpnSession();
    }
    await auth.ensureService(AuthService.ehallLoginService);
    final current = await ehall.currentUser();
    if (current == null) {
      throw AuthException('切换访问方式失败，请重新登录。');
    }
    user = current;
    _recreateServices();
  }

  Future<void> login(String username, String password) async {
    if (loginBusy) return;
    loginBusy = true;
    mfaChallenge = null;
    notifyListeners();
    try {
      await auth.login(username, password);
      await _finishLogin();
    } on MfaRequiredException catch (error) {
      mfaChallenge = error.challenge;
    } finally {
      loginBusy = false;
      notifyListeners();
    }
  }

  Future<void> _finishLogin() async {
    EhallUser? current;
    try {
      current = await ehall.currentUser();
    } catch (_) {
      current = null;
    }
    if (current == null) {
      // The ticket redirect might still be completing on a slow network.
      await Future<void>.delayed(const Duration(milliseconds: 350));
      current = await ehall.currentUser();
    }
    if (current == null) {
      throw AuthException('登录成功，但无法读取门户用户信息，请稍后重试。');
    }
    user = current;
    loggedIn = true;
    section = sectionHome;
    _recreateServices();
    await _persistCookiesNow();
  }

  Future<String> sendMfaCode(String type) async {
    if (loginBusy) return '';
    loginBusy = true;
    notifyListeners();
    try {
      return await auth.sendMfaCode(type);
    } finally {
      loginBusy = false;
      notifyListeners();
    }
  }

  Future<void> verifyMfa(
    String code, {
    required String type,
    bool trustDevice = false,
  }) async {
    if (loginBusy) return;
    loginBusy = true;
    notifyListeners();
    try {
      await auth.completeMfa(code, type: type, trustDevice: trustDevice);
      mfaChallenge = null;
      await _finishLogin();
    } on MfaRequiredException catch (error) {
      mfaChallenge = error.challenge;
    } finally {
      loginBusy = false;
      notifyListeners();
    }
  }

  void cancelMfa() {
    if (loginBusy) return;
    auth.cancelMfa();
    net.clearHostCookies('authserver.blcu.edu.cn');
    mfaChallenge = null;
    notifyListeners();
  }

  Future<void> logout() async {
    if (loginBusy) return;
    loginBusy = true;
    notifyListeners();
    try {
      auth.cancelMfa();
      mfaChallenge = null;
      await auth.logout();
      _cookieSaveTimer?.cancel();
      await _prefs?.remove(_cookieStorageKey);
      user = null;
      loggedIn = false;
      section = sectionHome;
      _recreateServices();
    } finally {
      loginBusy = false;
      notifyListeners();
    }
  }

  void goTo(int nextSection) {
    if (section == nextSection) return;
    section = nextSection;
    notifyListeners();
  }

  void goBackToMore() {
    if (section == sectionAbout) {
      goTo(sectionMore);
    }
  }

  void goBackToHub() {
    if (section == sectionNotices ||
        section == sectionHall ||
        section == sectionData ||
        section == sectionCalendar) {
      goTo(sectionHub);
    }
  }

  void _scheduleCookiePersist() {
    _cookieSaveTimer?.cancel();
    _cookieSaveTimer = Timer(const Duration(milliseconds: 250), () {
      unawaited(_persistCookiesNow());
    });
  }

  Future<void> _persistCookiesNow() async {
    final prefs = _prefs;
    if (prefs == null) return;
    try {
      if (net.cookieSnapshot.isEmpty) {
        await prefs.remove(_cookieStorageKey);
      } else {
        await prefs.setString(_cookieStorageKey, net.exportCookies());
      }
    } catch (_) {
      // Persistence is best-effort; the in-memory session remains usable.
    }
  }

  @override
  void dispose() {
    _cookieSaveTimer?.cancel();
    themeMode.dispose();
    iconStyle.dispose();
    super.dispose();
  }
}
