import 'package:material_ui/material_ui.dart';

import '../models/app_icon_style.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/brand_mark.dart';
import '../widgets/common.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key, required this.state});

  final AppState state;

  Future<void> _logout(BuildContext context) async {
    if (state.loginBusy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('退出登录'),
          content: const Text('退出后将清除本机保存的会话 Cookie，下次使用需要重新登录。'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('退出登录'),
            ),
          ],
        );
      },
    );
    if (confirmed == true) {
      await state.logout();
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = state.user;
    final name = (user?.name.trim().isNotEmpty ?? false)
        ? user!.name.trim()
        : (user?.account ?? '同学');
    final tiles = [
      (
        Icons.info_outline_rounded,
        '关于',
        '应用信息与数据来源',
        AppState.sectionAbout,
        const Color(0xFF5A6677),
      ),
    ];

    return PageScrollView(
      children: [
        const PageHeader(title: '更多'),
        SectionCard(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF0E3F80), Color(0xFF2F80D9)],
                  ),
                  borderRadius: BorderRadius.circular(15),
                ),
                alignment: Alignment.center,
                child: Text(
                  initialsFor(name),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                          ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      [
                        if ((user?.account ?? '').isNotEmpty)
                          '账号 ${user!.account}',
                        if ((user?.categoryName ?? '').isNotEmpty)
                          user!.categoryName,
                      ].join(' · '),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            fontSize: 12.5,
                          ),
                    ),
                  ],
                ),
              ),
              OutlinedButton(
                onPressed: state.loginBusy ? null : () => _logout(context),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(68, 38),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                child: const Text('退出'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _ThemeModeCard(state: state),
        const SizedBox(height: 16),
        _IconStyleCard(state: state),
        const SizedBox(height: 16),
        _WebVpnCard(state: state),
        const SizedBox(height: 16),
        SectionCard(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            children: [
              for (var i = 0; i < tiles.length; i++) ...[
                _MoreTile(
                  icon: tiles[i].$1,
                  title: tiles[i].$2,
                  subtitle: tiles[i].$3,
                  color: tiles[i].$5,
                  onTap: () => state.goTo(tiles[i].$4),
                ),
                if (i != tiles.length - 1)
                  const Divider(indent: 16, endIndent: 16),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _ThemeModeCard extends StatelessWidget {
  const _ThemeModeCard({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: '外观',
      subtitle: '默认跟随系统设置，也可以固定为浅色或深色',
      child: ValueListenableBuilder<ThemeMode>(
        valueListenable: state.themeMode,
        builder: (context, mode, _) {
          return SegmentedButton<ThemeMode>(
            segments: const [
              ButtonSegment(
                value: ThemeMode.system,
                label: Text('跟随系统'),
              ),
              ButtonSegment(
                value: ThemeMode.light,
                label: Text('浅色'),
              ),
              ButtonSegment(
                value: ThemeMode.dark,
                label: Text('深色'),
              ),
            ],
            selected: {mode},
            onSelectionChanged: (values) => state.setThemeMode(values.first),
            showSelectedIcon: false,
            expandedInsets: EdgeInsets.zero,
          );
        },
      ),
    );
  }
}

class _IconStyleCard extends StatelessWidget {
  const _IconStyleCard({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return SectionCard(
      title: '应用图标',
      child: ValueListenableBuilder<AppIconStyle>(
        valueListenable: state.iconStyle,
        builder: (context, selected, _) {
          return Row(
            children: [
              for (final style in AppIconStyle.values) ...[
                if (style != AppIconStyle.values.first)
                  const SizedBox(width: 18),
                Semantics(
                  button: true,
                  selected: style == selected,
                  label: '图标选项 ${style.index + 1}',
                  child: Material(
                    type: MaterialType.transparency,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () => state.setIconStyle(style),
                      child: Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: style == selected
                                ? palette.primary
                                : Colors.transparent,
                            width: 2.5,
                          ),
                        ),
                        child: BrandMark(size: 54, showShadow: false, style: style),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _WebVpnCard extends StatelessWidget {
  const _WebVpnCard({required this.state});

  final AppState state;

  Future<void> _toggle(BuildContext context, bool enabled) async {
    try {
      await state.setForceWebVpn(enabled);
    } catch (error) {
      if (!context.mounted) return;
      showAppSnack(context, 'WebVPN 设置失败：${displayError(error)}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final status = state.webVpnActive
        ? (state.forceWebVpn ? '已强制启用 WebVPN' : '已自动切换至 WebVPN')
        : '当前直连校园网';
    return SectionCard(
      title: '校园网访问',
      subtitle: '直连 ehall 失败时自动使用 vpn.blcu.edu.cn 转发全部校园网资源',
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  status,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  state.forceWebVpn
                      ? '关闭后恢复自动检测直连状态。'
                      : '开启后始终通过 WebVPN 访问校园网资源。',
                  style: theme.textTheme.bodySmall?.copyWith(fontSize: 12.5),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Switch(
            value: state.forceWebVpn,
            onChanged: state.loginBusy
                ? null
                : (value) => _toggle(context, value),
          ),
        ],
      ),
    );
  }
}

class _MoreTile extends StatelessWidget {
  const _MoreTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    final isDark = theme.brightness == Brightness.dark;
    final effective = isDark && color.computeLuminance() < 0.35
        ? Color.lerp(color, Colors.white, 0.38)!
        : color;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: effective.withValues(alpha: isDark ? 0.16 : 0.1),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, size: 20, color: effective),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: theme.textTheme.bodySmall?.copyWith(fontSize: 12.5),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: palette.textMuted,
              size: 22,
            ),
          ],
        ),
      ),
    );
  }
}
