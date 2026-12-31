import 'package:material_ui/material_ui.dart';

import '../services/auth_service.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/brand_mark.dart';
import '../widgets/common.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.state});

  final AppState state;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _mfaCodeController = TextEditingController();
  final _passwordFocus = FocusNode();
  bool _obscure = true;
  bool _mfaTrustDevice = false;
  bool _sendingMfaCode = false;
  String? _mfaType;
  String? _mfaMessage;
  String? _error;

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    _mfaCodeController.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (widget.state.loginBusy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _error = null;
      _mfaMessage = null;
    });
    final username = _usernameController.text.trim();
    final password = _passwordController.text;
    if (username.isEmpty) {
      setState(() { _error = '请输入学号或工号。'; });
      return;
    }
    if (password.isEmpty) {
      setState(() { _error = '请输入统一身份认证密码。'; });
      return;
    }
    try {
      await widget.state.login(username, password);
      if (!mounted) return;
      final challenge = widget.state.mfaChallenge;
      if (challenge != null) {
        setState(() {
          _mfaCodeController.clear();
          _mfaType = challenge.defaultType;
          _mfaTrustDevice = false;
          _mfaMessage = null;
        });
      }
    } catch (error) {
      if (!mounted) return;
      setState(() { _error = displayError(error); });
    }
  }

  Future<void> _sendMfaCode(String type) async {
    if (widget.state.loginBusy) return;
    setState(() {
      _mfaType = type;
      _error = null;
      _mfaMessage = null;
      _sendingMfaCode = true;
    });
    try {
      final message = await widget.state.sendMfaCode(type);
      if (!mounted) return;
      setState(() {
        _mfaMessage = message.isEmpty ? null : message;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = displayError(error);
      });
    } finally {
      if (mounted) {
        setState(() {
          _sendingMfaCode = false;
        });
      }
    }
  }

  Future<void> _verifyMfa(String type) async {
    if (widget.state.loginBusy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _mfaType = type;
      _error = null;
      _mfaMessage = null;
    });
    final code = _mfaCodeController.text.trim();
    if (code.isEmpty) {
      setState(() {
        _error = '请输入验证码。';
      });
      return;
    }
    try {
      await widget.state.verifyMfa(
        code,
        type: type,
        trustDevice: _mfaTrustDevice,
      );
      if (!mounted) return;
      final challenge = widget.state.mfaChallenge;
      if (challenge != null) {
        setState(() {
          _mfaCodeController.clear();
          _mfaType = challenge.defaultType;
          _mfaMessage = null;
        });
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = displayError(error);
      });
    }
  }

  void _cancelMfa() {
    if (widget.state.loginBusy) return;
    widget.state.cancelMfa();
    setState(() {
      _mfaCodeController.clear();
      _mfaType = null;
      _mfaTrustDevice = false;
      _mfaMessage = null;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final wideLayout = width >= 980;
    final busy = widget.state.loginBusy;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final challenge = widget.state.mfaChallenge;
    final selectedMfaType = challenge == null
        ? null
        : (challenge.methods.any((method) => method.type == _mfaType)
            ? _mfaType!
            : challenge.defaultType);

    final brandPanel = _BrandPanel(wide: wideLayout);
    final formCard = challenge != null
        ? _MfaCard(
            challenge: challenge,
            selectedType: selectedMfaType!,
            codeController: _mfaCodeController,
            trustDevice: _mfaTrustDevice,
            busy: busy,
            sendingCode: _sendingMfaCode,
            error: _error,
            message: _mfaMessage,
            onSelectType: (type) => setState(() {
              _mfaType = type;
            }),
            onTrustChanged: (value) => setState(() {
              _mfaTrustDevice = value;
            }),
            onSendCode: () => _sendMfaCode(selectedMfaType),
            onVerify: () => _verifyMfa(selectedMfaType),
            onCancel: _cancelMfa,
          )
        : _LoginCard(
            usernameController: _usernameController,
            passwordController: _passwordController,
            passwordFocus: _passwordFocus,
            obscure: _obscure,
            busy: busy,
            error: _error,
            onToggleObscure: () => setState(() { _obscure = !_obscure; }),
            onSubmit: _submit,
          );

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isDark
                ? const [
                    Color(0xFF08111C),
                    Color(0xFF0D1A2A),
                    Color(0xFF0B1522),
                  ]
                : const [
                    Color(0xFFE9F2FC),
                    Color(0xFFF6F9FD),
                    Color(0xFFEDF4FC),
                  ],
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              left: -120,
              top: -140,
              child: _GlowOrb(
                size: 360,
                color: const Color(0xFF2F80D9)
                    .withValues(alpha: isDark ? 0.18 : 0.12),
              ),
            ),
            Positioned(
              right: -90,
              bottom: -130,
              child: _GlowOrb(
                size: 320,
                color: const Color(0xFF1558A6)
                    .withValues(alpha: isDark ? 0.22 : 0.1),
              ),
            ),
            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(
                    horizontal: wideLayout ? 40 : 20,
                    vertical: 28,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1060),
                    child: wideLayout
                        ? Row(
                            children: [
                              Expanded(child: brandPanel),
                              const SizedBox(width: 56),
                              SizedBox(width: 420, child: formCard),
                            ],
                          )
                        : Column(
                            children: [
                              brandPanel,
                              const SizedBox(height: 26),
                              ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 430),
                                child: formCard,
                              ),
                            ],
                          ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BrandPanel extends StatelessWidget {
  const _BrandPanel({required this.wide});

  final bool wide;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    const features = [
      (Icons.campaign_outlined, '通知公告', '校内通知、新闻与教务信息集中浏览'),
      (Icons.grid_view_rounded, '办事大厅', '服务事项、办事指南与在线办理入口'),
      (Icons.school_outlined, '教务系统', '选课、成绩、考务与学籍信息'),
      (Icons.insights_outlined, '数据门户', '课表、食堂、预约与校园运行数据'),
    ];

    return Column(
      crossAxisAlignment:
          wide ? CrossAxisAlignment.start : CrossAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const BrandMark(size: 52),
            const SizedBox(width: 14),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'BLCU One',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                  ),
                ),
                Text(
                  '北语校园服务聚合客户端',
                  style: theme.textTheme.bodySmall?.copyWith(fontSize: 13),
                ),
              ],
            ),
          ],
        ),
        SizedBox(height: wide ? 42 : 22),
        Text(
          '一个入口，\n连接北语校园日常。',
          textAlign: wide ? TextAlign.start : TextAlign.center,
          style: (wide
                  ? theme.textTheme.displaySmall
                  : theme.textTheme.headlineSmall)
              ?.copyWith(
            fontSize: wide ? 38 : 26,
            fontWeight: FontWeight.w800,
            height: 1.28,
            letterSpacing: -0.8,
            color: palette.textPrimary,
          ),
        ),
        const SizedBox(height: 14),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 470),
          child: Text(
            '聚合通知公告、办事大厅、教务系统、数据门户、校历与体育系统，减少在多个站点间来回切换。',
            textAlign: wide ? TextAlign.start : TextAlign.center,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: palette.textSecondary,
              height: 1.65,
              fontSize: 15,
            ),
          ),
        ),
        SizedBox(height: wide ? 34 : 20),
        if (wide)
          ...features.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: palette.surfaceAlt,
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(color: palette.border),
                    ),
                    child: Icon(item.$1, size: 19, color: palette.primary),
                  ),
                  const SizedBox(width: 13),
                  Text(
                    item.$2,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      item.$3,
                      style: theme.textTheme.bodySmall?.copyWith(fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: features
                .map(
                  (item) => StatusPill(
                    label: item.$2,
                    icon: item.$1,
                  ),
                )
                .toList(),
          ),
        if (wide) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(
                Icons.verified_user_outlined,
                size: 15,
                color: palette.textSecondary,
              ),
              const SizedBox(width: 6),
              Text(
                '凭据仅提交至学校统一身份认证，本应用不保存密码',
                style: theme.textTheme.bodySmall?.copyWith(fontSize: 12),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _LoginCard extends StatelessWidget {
  const _LoginCard({
    required this.usernameController,
    required this.passwordController,
    required this.passwordFocus,
    required this.obscure,
    required this.busy,
    required this.error,
    required this.onToggleObscure,
    required this.onSubmit,
  });

  final TextEditingController usernameController;
  final TextEditingController passwordController;
  final FocusNode passwordFocus;
  final bool obscure;
  final bool busy;
  final String? error;
  final VoidCallback onToggleObscure;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    return _AuthCard(
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '统一身份认证登录',
              style: theme.textTheme.titleLarge?.copyWith(fontSize: 21),
            ),
            const SizedBox(height: 6),
            Text(
              '使用北京语言大学统一身份认证账号登录',
              style: theme.textTheme.bodySmall?.copyWith(fontSize: 13),
            ),
            const SizedBox(height: 24),
            TextField(
              controller: usernameController,
              enabled: !busy,
              autofocus: true,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.username],
              decoration: const InputDecoration(
                labelText: '学号 / 工号',
                hintText: '请输入学号或工号',
                prefixIcon: Icon(Icons.badge_outlined, size: 20),
              ),
              onSubmitted: (_) => passwordFocus.requestFocus(),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: passwordController,
              focusNode: passwordFocus,
              enabled: !busy,
              obscureText: obscure,
              enableSuggestions: false,
              autocorrect: false,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.password],
              decoration: InputDecoration(
                labelText: '密码',
                hintText: '请输入统一身份认证密码',
                prefixIcon: const Icon(Icons.lock_outline_rounded, size: 20),
                suffixIcon: IconButton(
                  tooltip: obscure ? '显示密码' : '隐藏密码',
                  onPressed: onToggleObscure,
                  icon: Icon(
                    obscure
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    size: 20,
                  ),
                ),
              ),
              onSubmitted: (_) => onSubmit(),
            ),
            if (error != null) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: palette.dangerBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: palette.dangerBorder),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.error_outline_rounded,
                      size: 17,
                      color: palette.danger,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        error!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: palette.dangerText,
                          fontSize: 13,
                          height: 1.45,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 20),
            FilledButton(
              onPressed: busy ? null : onSubmit,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
              ),
              child: busy
                  ? Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: theme.colorScheme.onPrimary,
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Text('正在完成安全验证并登录…'),
                      ],
                    )
                  : const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.login_rounded, size: 19),
                        SizedBox(width: 8),
                        Text('登录'),
                      ],
                    ),
            ),
            const SizedBox(height: 14),
            Text(
              '登录时会自动完成滑块安全验证。密码仅用于本次 AES 加密提交，不会保存在本地。',
              style: theme.textTheme.bodySmall?.copyWith(
                fontSize: 12,
                height: 1.55,
              ),
            ),
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  size: 15,
                  color: palette.textSecondary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '本应用为非官方客户端，与北京语言大学信息化办公室没有任何关系。',
                    style: theme.textTheme.bodySmall?.copyWith(fontSize: 11.5),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AuthCard extends StatelessWidget {
  const _AuthCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    final isDark = theme.brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.fromLTRB(28, 30, 28, 24),
      decoration: BoxDecoration(
        color: isDark ? palette.surface : Colors.white.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: isDark ? palette.border : Colors.white),
        boxShadow: [
          BoxShadow(
            color: palette.shadow,
            blurRadius: 36,
            offset: const Offset(0, 16),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _MfaCard extends StatelessWidget {
  const _MfaCard({
    required this.challenge,
    required this.selectedType,
    required this.codeController,
    required this.trustDevice,
    required this.busy,
    required this.sendingCode,
    required this.error,
    required this.message,
    required this.onSelectType,
    required this.onTrustChanged,
    required this.onSendCode,
    required this.onVerify,
    required this.onCancel,
  });

  final AuthMfaChallenge challenge;
  final String selectedType;
  final TextEditingController codeController;
  final bool trustDevice;
  final bool busy;
  final bool sendingCode;
  final String? error;
  final String? message;
  final ValueChanged<String> onSelectType;
  final ValueChanged<bool> onTrustChanged;
  final VoidCallback onSendCode;
  final VoidCallback onVerify;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    final verifying = busy && !sendingCode;
    return _AuthCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '二次身份验证',
            style: theme.textTheme.titleLarge?.copyWith(fontSize: 21),
          ),
          const SizedBox(height: 6),
          Text(
            '当前网络环境需要额外验证，请选择验证方式并输入验证码',
            style: theme.textTheme.bodySmall?.copyWith(fontSize: 13),
          ),
          const SizedBox(height: 20),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final method in challenge.methods)
                ChoiceChip(
                  label: Text(method.name),
                  selected: method.type == selectedType,
                  onSelected: busy
                      ? null
                      : (selected) {
                          if (selected) onSelectType(method.type);
                        },
                ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            controller: codeController,
            enabled: !busy,
            autofocus: true,
            keyboardType: TextInputType.text,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.oneTimeCode],
            decoration: const InputDecoration(
              labelText: '验证码',
              hintText: '请输入收到的动态验证码',
              prefixIcon: Icon(Icons.verified_user_outlined, size: 20),
            ),
            onSubmitted: (_) => onVerify(),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: busy ? null : onSendCode,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(46),
            ),
            icon: sendingCode
                ? SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: theme.colorScheme.primary,
                    ),
                  )
                : const Icon(Icons.send_outlined, size: 18),
            label: Text(sendingCode ? '正在发送验证码…' : '获取验证码'),
          ),
          if (challenge.allowTrustDevice) ...[
            const SizedBox(height: 6),
            Material(
              type: MaterialType.transparency,
              child: CheckboxListTile(
                value: trustDevice,
                onChanged: busy
                    ? null
                    : (value) => onTrustChanged(value ?? false),
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                dense: true,
                title: Text(
                  '信任此设备，下次登录无需二次验证',
                  style: theme.textTheme.bodySmall?.copyWith(fontSize: 13),
                ),
              ),
            ),
          ],
          if (error != null) ...[
            const SizedBox(height: 12),
            _Banner(
              message: error!,
              icon: Icons.error_outline_rounded,
              color: palette.danger,
              textColor: palette.dangerText,
              background: palette.dangerBg,
              border: palette.dangerBorder,
            ),
          ] else if (message != null) ...[
            const SizedBox(height: 12),
            _Banner(
              message: message!,
              icon: Icons.info_outline_rounded,
              color: palette.info,
              textColor: palette.infoText,
              background: palette.infoBg,
              border: palette.infoBorder,
            ),
          ],
          const SizedBox(height: 18),
          FilledButton(
            onPressed: busy ? null : onVerify,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(50),
            ),
            child: verifying
                ? Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: theme.colorScheme.onPrimary,
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Text('正在验证并登录…'),
                    ],
                  )
                : const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.verified_rounded, size: 19),
                      SizedBox(width: 8),
                      Text('验证并登录'),
                    ],
                  ),
          ),
          const SizedBox(height: 6),
          TextButton.icon(
            onPressed: busy ? null : onCancel,
            icon: const Icon(Icons.arrow_back_rounded, size: 18),
            label: const Text('返回账号登录'),
          ),
          const SizedBox(height: 6),
          Text(
            '二次验证由学校统一身份认证提供，验证码仅用于本次登录。',
            style: theme.textTheme.bodySmall?.copyWith(
              fontSize: 12,
              height: 1.55,
            ),
          ),
        ],
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({
    required this.message,
    required this.icon,
    required this.color,
    required this.textColor,
    required this.background,
    required this.border,
  });

  final String message;
  final IconData icon;
  final Color color;
  final Color textColor;
  final Color background;
  final Color border;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 17, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: textColor, fontSize: 13, height: 1.45),
            ),
          ),
        ],
      ),
    );
  }
}

class _GlowOrb extends StatelessWidget {
  const _GlowOrb({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [color, color.withValues(alpha: 0)],
          ),
        ),
      ),
    );
  }
}
