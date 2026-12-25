import 'package:flutter_widget_from_html/flutter_widget_from_html.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key, required this.state});

  final AppState state;

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  static const _cacheKey = 'blcu_one_calendar_html_v1';
  late Future<_CalendarResult> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_CalendarResult> _load() async {
    try {
      final html = await widget.state.ehall.fetchCalendarHtml();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_cacheKey, html);
      return _CalendarResult(html: html, fromCache: false);
    } catch (error) {
      final prefs = await SharedPreferences.getInstance();
      final cached = prefs.getString(_cacheKey);
      if (cached != null && cached.trim().isNotEmpty) {
        return _CalendarResult(html: cached, fromCache: true);
      }
      rethrow;
    }
  }

  void _reload() {
    setState(() { _future = _load(); });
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
    final palette = context.palette;
    return PageScrollView(
      onRefresh: _refresh,
      children: [
        PageHeader(
          title: '校历',
          subtitle: '北京语言大学校历与教学安排',
          trailing: OutlinedButton.icon(
            onPressed: () => openExternalUrl(
              context,
              'https://ehall.blcu.edu.cn/index.html#/xl',
            ),
            icon: const Icon(Icons.open_in_new_rounded, size: 16),
            label: const Text('原文页面'),
          ),
        ),
        FutureBuilder<_CalendarResult>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting &&
                !snapshot.hasData) {
              return const SectionCard(
                child: LoadingView(message: '正在加载校历…'),
              );
            }
            if (snapshot.hasError) {
              return SectionCard(
                child: ErrorStateView(
                  title: '校历加载失败',
                  message: displayError(snapshot.error),
                  onRetry: _reload,
                ),
              );
            }
            final result = snapshot.data;
            if (result == null) {
              return const SectionCard(
                child: EmptyStateView(title: '暂无校历内容'),
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (result.fromCache) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: palette.warningBg,
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(color: palette.warningBorder),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.history_rounded,
                          size: 17,
                          color: palette.warning,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '校历接口暂时不可用，当前显示上次成功加载的缓存内容，下拉可重试刷新。',
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(
                                  color: palette.warningText,
                                  fontSize: 12.5,
                                ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                SectionCard(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
                  child: HtmlWidget(
                    sanitizeHtmlForTheme(result.html),
                    textStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontSize: 14.5,
                          height: 1.75,
                        ),
                    onTapUrl: (url) async {
                      await openExternalUrl(context, url);
                      return true;
                    },
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      size: 14,
                      color: palette.textSecondary,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '校历内容来自信息门户，图片与下载链接以学校发布为准。',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _CalendarResult {
  const _CalendarResult({required this.html, required this.fromCache});

  final String html;
  final bool fromCache;
}
