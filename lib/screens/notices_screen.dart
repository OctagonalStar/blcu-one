import 'package:material_ui/material_ui.dart';

import '../services/ehall_api.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'notice_detail_screen.dart';

class NoticesScreen extends StatefulWidget {
  const NoticesScreen({super.key, required this.state});

  final AppState state;

  @override
  State<NoticesScreen> createState() => _NoticesScreenState();
}

class _NoticesScreenState extends State<NoticesScreen> {
  String _columnId = '';
  int _page = 1;
  int _totalPages = 1;
  int _totalCount = 0;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  List<NoticeItem> _items = const [];

  EhallApi get _api => widget.state.ehall;

  @override
  void initState() {
    super.initState();
    _reload('');
  }

  Future<void> _reload(String columnId) async {
    setState(() {
      _columnId = columnId;
      _loading = true;
      _loadingMore = false;
      _error = null;
      _items = const [];
      _page = 1;
      _totalPages = 1;
      _totalCount = 0;
    });
    try {
      final result = await _api.fetchNotices(columnId: columnId, page: 1);
      if (!mounted || _columnId != columnId) return;
      setState(() {
        _items = result.items;
        _page = 1;
        _totalPages = result.totalPages;
        _totalCount = result.totalCount;
        _loading = false;
      });
    } catch (error) {
      if (!mounted || _columnId != columnId) return;
      setState(() {
        _error = displayError(error);
        _loading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loading || _loadingMore || _page >= _totalPages) return;
    final nextPage = _page + 1;
    setState(() { _loadingMore = true; });
    try {
      final result = await _api.fetchNotices(
        columnId: _columnId,
        page: nextPage,
      );
      if (!mounted) return;
      setState(() {
        _page = nextPage;
        _totalPages = result.totalPages;
        _totalCount = result.totalCount;
        _items = [..._items, ...result.items];
        _loadingMore = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() { _loadingMore = false; });
      showAppSnack(context, '加载更多失败：${displayError(error)}');
    }
  }

  @override
  Widget build(BuildContext context) {
    return PageScrollView(
      onRefresh: () => _reload(_columnId),
      children: [
        PageHeader(
          title: '通知公告',
          subtitle: '校园通知、新闻与各类信息，来自信息门户公开栏目',
          trailing: _totalCount > 0 && !_loading
              ? StatusPill(
                  label: '共 $_totalCount 条',
                  icon: Icons.article_outlined,
                )
              : null,
        ),
        _ColumnSelector(
          selectedId: _columnId,
          onSelected: (id) {
            if (id == _columnId) return;
            _reload(id);
          },
        ),
        const SizedBox(height: 16),
        if (_loading)
          const LoadingView(message: '正在加载通知公告…')
        else if (_error != null)
          ErrorStateView(
            message: _error!,
            onRetry: () => _reload(_columnId),
          )
        else if (_items.isEmpty)
          const EmptyStateView(
            title: '该栏目暂无通知',
            message: '可以切换到其他栏目，或下拉刷新后重试。',
            icon: Icons.notifications_none_rounded,
          )
        else ...[
          for (var i = 0; i < _items.length; i++) ...[
            _NoticeCard(
              item: _items[i],
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => NoticeDetailScreen(
                      state: widget.state,
                      item: _items[i],
                    ),
                  ),
                );
              },
            ),
            if (i != _items.length - 1) const SizedBox(height: 10),
          ],
          const SizedBox(height: 16),
          if (_page < _totalPages)
            OutlinedButton(
              onPressed: _loadingMore ? null : _loadMore,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(46),
              ),
              child: _loadingMore
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2.2),
                    )
                  : Text('加载更多（第 $_page / $_totalPages 页）'),
            )
          else
            Center(
              child: Text(
                '已加载全部 ${_items.length} 条',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
        ],
      ],
    );
  }
}

class _ColumnSelector extends StatelessWidget {
  const _ColumnSelector({
    required this.selectedId,
    required this.onSelected,
  });

  final String selectedId;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(
        children: [
          for (final column in EhallApi.noticeColumns) ...[
            ChoiceChip(
              label: Text(column.name),
              selected: selectedId == column.id,
              onSelected: (_) => onSelected(column.id),
              showCheckmark: false,
              labelStyle: TextStyle(
                fontSize: 13,
                fontWeight:
                    selectedId == column.id ? FontWeight.w700 : FontWeight.w500,
                color: selectedId == column.id
                    ? palette.primary
                    : palette.textSecondary,
              ),
            ),
            const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }
}

class _NoticeCard extends StatelessWidget {
  const _NoticeCard({required this.item, required this.onTap});

  final NoticeItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    final metaParts = <String>[
      if (item.department.isNotEmpty) item.department,
      if (item.column.isNotEmpty) item.column,
    ];
    return Material(
      color: palette.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: palette.border),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (item.isTop) ...[
                          const Padding(
                            padding: EdgeInsets.only(top: 1),
                            child: StatusPill(
                              label: '置顶',
                              color: Color(0xFFC4402F),
                            ),
                          ),
                          const SizedBox(width: 7),
                        ],
                        Expanded(
                          child: Text(
                            item.title,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                              height: 1.45,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (item.summary.isNotEmpty) ...[
                      const SizedBox(height: 7),
                      Text(
                        item.summary,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontSize: 13,
                          height: 1.55,
                          color: palette.textSecondary,
                        ),
                      ),
                    ],
                    const SizedBox(height: 9),
                    Wrap(
                      spacing: 8,
                      runSpacing: 5,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (item.column.isNotEmpty)
                          StatusPill(
                            label: item.column,
                            color: palette.primary,
                          ),
                        if (metaParts.isNotEmpty)
                          Text(
                            metaParts.join(' · '),
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontSize: 12,
                            ),
                          ),
                        if (item.date.isNotEmpty)
                          Text(
                            item.date,
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontSize: 12,
                            ),
                          ),
                        if (item.attachments.isNotEmpty)
                          Icon(
                            Icons.attach_file_rounded,
                            size: 14,
                            color: palette.textSecondary,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: palette.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
