import 'package:material_ui/material_ui.dart';

import '../services/tyjx_service.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/html_table_view.dart';

class SportsScreen extends StatefulWidget {
  const SportsScreen({super.key, required this.state});

  final AppState state;

  @override
  State<SportsScreen> createState() => _SportsScreenState();
}

class _SportsScreenState extends State<SportsScreen> {
  late Future<TyjxResult> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.state.tyjx.fetchExerciseData();
  }

  void _reload() {
    setState(() { _future = widget.state.tyjx.fetchExerciseData(); });
  }

  Future<void> _refresh() async {
    _reload();
    try {
      await _future;
    } catch (_) {
      // Error state is rendered below.
    }
  }

  @override
  Widget build(BuildContext context) {
    return PageScrollView(
      onRefresh: _refresh,
      children: [
        PageHeader(
          title: '体育系统',
          trailing: OutlinedButton.icon(
            onPressed: () => openExternalUrl(
              context,
              'https://tyjx.blcu.edu.cn/main.php',
            ),
            icon: const Icon(Icons.open_in_new_rounded, size: 16),
            label: const Text('浏览器打开'),
          ),
        ),
        FutureBuilder<TyjxResult>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting &&
                !snapshot.hasData) {
              return const SectionCard(
                child: LoadingView(message: '正在读取体育系统数据…'),
              );
            }
            if (snapshot.hasError) {
              return SectionCard(
                child: ErrorStateView(
                  title: '体育系统数据加载失败',
                  message: displayError(snapshot.error),
                  onRetry: _reload,
                ),
              );
            }
            final result = snapshot.data;
            if (result == null) {
              return const SectionCard(
                child: EmptyStateView(title: '暂无体育数据'),
              );
            }
            if (result.sections.isEmpty) {
              return SectionCard(
                child: EmptyStateView(
                  title: '暂未定位到课外锻炼数据',
                  message: result.message.isNotEmpty
                      ? result.message
                      : '体育系统未返回可展示的锻炼数据，可稍后重试或前往原系统查看。',
                  icon: Icons.directions_run_rounded,
                  action: Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    alignment: WrapAlignment.center,
                    children: [
                      FilledButton.icon(
                        onPressed: _reload,
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                        label: const Text('重新检测'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => openExternalUrl(
                          context,
                          'https://tyjx.blcu.edu.cn/main.php',
                        ),
                        icon: const Icon(Icons.open_in_new_rounded, size: 17),
                        label: const Text('在浏览器打开'),
                      ),
                    ],
                  ),
                ),
              );
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final section in result.sections) ...[
                  _SportsSectionCard(section: section),
                  const SizedBox(height: 14),
                ],
                if (result.message.isNotEmpty) ...[
                  Text(
                    result.message,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 10),
                ],
                OutlinedButton.icon(
                  onPressed: () => openExternalUrl(
                    context,
                    'https://tyjx.blcu.edu.cn/main.php',
                  ),
                  icon: const Icon(Icons.open_in_new_rounded, size: 17),
                  label: const Text('在浏览器打开体育系统'),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _SportsSectionCard extends StatelessWidget {
  const _SportsSectionCard({required this.section});

  final TyjxPageSection section;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    return SectionCard(
      title: section.title,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (section.tables.isNotEmpty)
            HtmlTablesColumn(tables: section.tables),
          if (section.plainText.trim().isNotEmpty) ...[
            if (section.tables.isNotEmpty) const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: palette.surfaceAlt,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: palette.border),
              ),
              child: Text(
                section.plainText,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontSize: 12.5,
                  height: 1.65,
                  color: palette.textPrimary,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
