import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;
import 'package:shared_preferences/shared_preferences.dart';

import '../services/auth_service.dart';
import '../services/ehall_api.dart';
import '../services/jwxt_api.dart';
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

  late final NetClient net;
  late AuthService auth;
  late EhallApi ehall;
  late JwxtApi jwxt;
  late TyjxService tyjx;
  late LibraryService library;

  final ValueNotifier<ThemeMode> themeMode = ValueNotifier(ThemeMode.system);
  SharedPreferences? _prefs;
  Timer? _cookieSaveTimer;

  bool initializing = true;
  bool loggedIn = false;
  bool loginBusy = false;
  EhallUser? user;
  int section = sectionHome;
  String? startupError;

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
      final storedCookies = _prefs?.getString(_cookieStorageKey);
      if (storedCookies != null && storedCookies.isNotEmpty) {
        net.importCookies(storedCookies);
      }
      net.onCookiesChanged = _scheduleCookiePersist;
      jwxt = JwxtApi(net: net, auth: auth);
      tyjx = TyjxService(net: net, auth: auth);
      library = LibraryService(net: net);

      EhallUser? current = await ehall.currentUser();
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

  Future<void> login(String username, String password) async {
    if (loginBusy) return;
    loginBusy = true;
    notifyListeners();
    try {
      await auth.login(username, password);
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
      jwxt = JwxtApi(net: net, auth: auth);
      tyjx = TyjxService(net: net, auth: auth);
      library = LibraryService(net: net);
      await _persistCookiesNow();
    } finally {
      loginBusy = false;
      notifyListeners();
    }
  }

  Future<void> logout() async {
    if (loginBusy) return;
    loginBusy = true;
    notifyListeners();
    try {
      await auth.logout();
      _cookieSaveTimer?.cancel();
      await _prefs?.remove(_cookieStorageKey);
      user = null;
      loggedIn = false;
      section = sectionHome;
      jwxt = JwxtApi(net: net, auth: auth);
      tyjx = TyjxService(net: net, auth: auth);
      library = LibraryService(net: net);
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
    if (section == sectionCalendar ||
        section == sectionSports ||
        section == sectionLibrary ||
        section == sectionAbout) {
      goTo(sectionMore);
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
    super.dispose();
  }
}
