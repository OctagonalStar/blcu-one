import 'package:material_ui/material_ui.dart';

import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/brand_mark.dart';
import '../widgets/common.dart';

class AboutScreen extends StatefulWidget {
  const AboutScreen({super.key, required this.state});

  final AppState state;

  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends State<AboutScreen> {
  Future<void> _logout() async {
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
    if (confirmed != true || !mounted) return;
    await widget.state.logout();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    return PageScrollView(
      children: [
        PageHeader(
          title: '关于',
          subtitle: 'BLCU One · 北语校园服务聚合客户端',
        ),
        SectionCard(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              BrandMark(size: 58, style: widget.state.iconStyle.value),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'BLCU One',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        fontSize: 22,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '版本 0.1.0 · Android / Linux / Windows',
                      style: theme.textTheme.bodySmall?.copyWith(fontSize: 12.5),
                    ),
                    const SizedBox(height: 8),
                    const StatusPill(
                      label: '非官方客户端',
                      color: Color(0xFF9A5B13),
                      icon: Icons.info_outline_rounded,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: palette.warningBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: palette.warningBorder),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.gavel_rounded,
                size: 21,
                color: palette.warning,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '重要声明',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: palette.warningText,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '本软件与 北京语言大学信息化办公室 没有任何关系',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: palette.warningText,
                        height: 1.6,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '本应用为个人开发的第三方聚合工具，不代表北京语言大学及其信息化办公室，也未获得其授权、认可或支持。',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontSize: 12.5,
                        height: 1.6,
                        color: palette.warningText,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: '功能范围',
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: const [
              StatusPill(label: '统一身份认证登录', icon: Icons.lock_outline_rounded),
              StatusPill(label: '通知公告', icon: Icons.campaign_outlined),
              StatusPill(label: '办事大厅', icon: Icons.grid_view_rounded),
              StatusPill(label: '教务系统', icon: Icons.school_outlined),
              StatusPill(label: '数据门户', icon: Icons.insights_outlined),
              StatusPill(label: '校历', icon: Icons.calendar_month_outlined),
              StatusPill(label: '体育系统', icon: Icons.directions_run_rounded),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: '数据来源',
          subtitle: '所有请求直接发往学校系统，不经过第三方服务器',
          child: Column(
            children: const [
              _SourceRow(
                icon: Icons.verified_user_outlined,
                title: '统一身份认证',
                subtitle: 'authserver.blcu.edu.cn',
              ),
              Divider(height: 1),
              _SourceRow(
                icon: Icons.web_outlined,
                title: '信息门户 · 通知公告 · 办事大厅 · 数据门户',
                subtitle: 'ehall.blcu.edu.cn / apps.blcu.edu.cn',
              ),
              Divider(height: 1),
              _SourceRow(
                icon: Icons.school_outlined,
                title: '教务系统',
                subtitle: 'jwxt.blcu.edu.cn',
              ),
              Divider(height: 1),
              _SourceRow(
                icon: Icons.directions_run_rounded,
                title: '体育系统',
                subtitle: 'tyjx.blcu.edu.cn',
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: '登录与隐私',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _PolicyRow(
                icon: Icons.password_rounded,
                text: '账号密码仅用于向学校统一身份认证系统登录，密码不会保存在本机。',
              ),
              const _PolicyRow(
                icon: Icons.cookie_outlined,
                text: '为保持登录状态，应用会在本机保存学校系统颁发的会话 Cookie，退出登录后会清除。',
              ),
              const _PolicyRow(
                icon: Icons.cloud_done_outlined,
                text: '本应用不收集、不上传任何个人数据，也不包含统计或广告 SDK。',
              ),
              const _PolicyRow(
                icon: Icons.warning_amber_rounded,
                text: '系统接口可能随学校升级而调整，若个别功能暂时不可用，请以学校官方系统为准。',
              ),
              const SizedBox(height: 6),
              OutlinedButton.icon(
                onPressed: widget.state.loginBusy ? null : _logout,
                icon: const Icon(Icons.logout_rounded, size: 18),
                label: const Text('退出登录'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Center(
          child: Text(
            'BLCU One 使用 Flutter 构建。本应用与北京语言大学信息化办公室没有任何关系。',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
        ),
      ],
    );
  }
}

class _SourceRow extends StatelessWidget {
  const _SourceRow({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: context.palette.surfaceMuted,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: context.palette.primary),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        fontSize: 13.5,
                      ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontSize: 12,
                      ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PolicyRow extends StatelessWidget {
  const _PolicyRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 11),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 16, color: context.palette.primary),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontSize: 13.5,
                    height: 1.6,
                    color: context.palette.textSecondary,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}
