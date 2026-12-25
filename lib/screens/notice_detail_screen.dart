import 'package:material_ui/material_ui.dart';
import 'package:flutter_widget_from_html/flutter_widget_from_html.dart';

import '../services/ehall_api.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

class NoticeDetailScreen extends StatefulWidget {
  const NoticeDetailScreen({
    super.key,
    required this.state,
    required this.item,
  });

  final AppState state;
  final NoticeItem item;

  @override
  State<NoticeDetailScreen> createState() => _NoticeDetailScreenState();
}

class _NoticeDetailScreenState extends State<NoticeDetailScreen> {
  late Future<NoticeDetail> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<NoticeDetail> _load() {
    return widget.state.ehall.fetchNoticeDetail(widget.item);
  }

  void _retry() {
    setState(() { _future = _load(); });
  }

  String _fallbackUrl(NoticeDetail? detail) {
    if (detail != null && detail.fallbackUrl.isNotEmpty) {
      return detail.fallbackUrl;
    }
    if (widget.item.pcUrl.isNotEmpty) return widget.item.pcUrl;
    return 'https://ehall.blcu.edu.cn/index.html#/ggDetail?GGDM='
        '${Uri.encodeQueryComponent(widget.item.id)}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('通知详情'),
        actions: [
          FutureBuilder<NoticeDetail>(
            future: _future,
            builder: (context, snapshot) {
              return IconButton(
                tooltip: '在浏览器打开原文',
                onPressed: () => openExternalUrl(
                  context,
                  _fallbackUrl(snapshot.data),
                ),
                icon: const Icon(Icons.open_in_new_rounded, size: 20),
              );
            },
          ),
        ],
      ),
      body: FutureBuilder<NoticeDetail>(
        future: _future,
        builder: (context, snapshot) {
          final palette = context.palette;
          final data = snapshot.data;
          final title = data?.title.isNotEmpty == true
              ? data!.title
              : widget.item.title;
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return PageScrollView(
              children: [
                _NoticeHeader(item: widget.item, title: title),
                const LoadingView(message: '正在获取通知正文…'),
              ],
            );
          }
          if (snapshot.hasError) {
            return PageScrollView(
              children: [
                _NoticeHeader(item: widget.item, title: title),
                SectionCard(
                  borderColor: palette.dangerBorder,
                  color: palette.dangerBg,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.info_outline_rounded,
                            size: 18,
                            color: palette.danger,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '未能加载通知正文',
                            style: Theme.of(context)
                                .textTheme
                                .titleSmall
                                ?.copyWith(color: palette.dangerText),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        displayError(snapshot.error),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: palette.dangerText,
                            ),
                      ),
                      if (widget.item.summary.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Text(
                          '通知摘要',
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          widget.item.summary,
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                height: 1.7,
                                color: palette.textSecondary,
                              ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          FilledButton.icon(
                            onPressed: _retry,
                            icon: const Icon(Icons.refresh_rounded, size: 18),
                            label: const Text('重试'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () =>
                                openExternalUrl(context, _fallbackUrl(null)),
                            icon: const Icon(Icons.open_in_new_rounded, size: 17),
                            label: const Text('在浏览器打开原文'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            );
          }
          final detail = data!;
          final meta = <String, String>{
            ...widgetFallbackMeta(widget.item),
            ...detail.meta,
          };
          return PageScrollView(
            children: [
              _NoticeHeader(item: widget.item, title: title, meta: meta),
              SectionCard(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (detail.html.trim().isNotEmpty)
                      HtmlWidget(
                        sanitizeHtmlForTheme(detail.html),
                        textStyle: Theme.of(context)
                            .textTheme
                            .bodyMedium
                            ?.copyWith(fontSize: 15, height: 1.8),
                        onTapUrl: (url) async {
                          await openExternalUrl(context, url);
                          return true;
                        },
                      )
                    else
                      SelectableText(
                        detail.plainText.isNotEmpty
                            ? detail.plainText
                            : widget.item.summary,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontSize: 15,
                              height: 1.8,
                            ),
                      ),
                    if (detail.attachmentNames.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      const Divider(),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Icon(
                            Icons.attach_file_rounded,
                            size: 17,
                            color: palette.textSecondary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '附件',
                            style: Theme.of(context)
                                .textTheme
                                .titleSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                      const SizedBox(height: 9),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final name in detail.attachmentNames)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: palette.surfaceMuted,
                                borderRadius: BorderRadius.circular(9),
                                border: Border.all(color: palette.border),
                              ),
                              child: Text(
                                name,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(
                                      fontSize: 12.5,
                                      color: palette.primary,
                                      fontWeight: FontWeight.w500,
                                    ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: () =>
                    openExternalUrl(context, _fallbackUrl(detail)),
                icon: const Icon(Icons.open_in_new_rounded, size: 17),
                label: const Text('在浏览器打开原文 / 数字北语'),
              ),
              const SizedBox(height: 10),
              Center(
                child: Text(
                  '内容来自北京语言大学信息门户，本应用仅作展示。',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Map<String, String> widgetFallbackMeta(NoticeItem item) => {
        if (item.department.isNotEmpty) '发布单位': item.department,
        if (item.date.isNotEmpty) '发布时间': item.date,
        if (item.author.isNotEmpty) '作者': item.author,
      };
}

class _NoticeHeader extends StatelessWidget {
  const _NoticeHeader({
    required this.item,
    required this.title,
    this.meta,
  });

  final NoticeItem item;
  final String title;
  final Map<String, String>? meta;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    final metaMap = meta ??
        {
          if (item.department.isNotEmpty) '发布单位': item.department,
          if (item.date.isNotEmpty) '发布时间': item.date,
          if (item.author.isNotEmpty) '作者': item.author,
        };
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (item.column.isNotEmpty)
                StatusPill(label: item.column, color: palette.primary),
              if (item.isTop)
                const StatusPill(
                  label: '置顶',
                  color: Color(0xFFC4402F),
                  icon: Icons.push_pin_outlined,
                ),
              if (item.attachments.isNotEmpty)
                const StatusPill(
                  label: '含附件',
                  color: Color(0xFF5A6677),
                  icon: Icons.attach_file_rounded,
                ),
            ],
          ),
          const SizedBox(height: 12),
          SelectableText(
            title,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontSize: 23,
              fontWeight: FontWeight.w800,
              height: 1.4,
            ),
          ),
          if (metaMap.isNotEmpty) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 16,
              runSpacing: 8,
              children: [
                for (final entry in metaMap.entries)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${entry.key}：',
                        style: theme.textTheme.bodySmall?.copyWith(fontSize: 12.5),
                      ),
                      Text(
                        entry.value,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontSize: 12.5,
                          color: palette.textPrimary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
