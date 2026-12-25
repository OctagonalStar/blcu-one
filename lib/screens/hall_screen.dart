import 'package:material_ui/material_ui.dart';

import '../services/ehall_api.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'hall_detail_screen.dart';

class HallScreen extends StatefulWidget {
  const HallScreen({super.key, required this.state});

  final AppState state;

  @override
  State<HallScreen> createState() => _HallScreenState();
}

class _HallScreenState extends State<HallScreen> {
  final _searchController = TextEditingController();
  List<HallCategory> _categories = const [];
  List<HallItem> _items = const [];
  String _selectedCategory = '';
  String _query = '';
  int _page = 1;
  int _total = 0;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  int _requestToken = 0;

  EhallApi get _api => widget.state.ehall;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    final token = ++_requestToken;
    setState(() {
      _loading = true;
      _error = null;
      _loadingMore = false;
      _items = const [];
      _page = 1;
    });
    try {
      final categories = await _api.fetchHallCategories();
      final pageResult = await _api.fetchHallItems(
        categoryId: _selectedCategory,
        search: _query,
        page: 1,
      );
      if (!mounted || token != _requestToken) return;
      setState(() {
        _categories = categories;
        _items = pageResult.items;
        _total = pageResult.total;
        _page = 1;
        _loading = false;
      });
    } catch (error) {
      if (!mounted || token != _requestToken) return;
      setState(() {
        _error = displayError(error);
        _loading = false;
      });
    }
  }

  Future<void> _refreshItemsOnly() async {
    final token = ++_requestToken;
    setState(() {
      _loading = true;
      _error = null;
      _loadingMore = false;
      _items = const [];
      _page = 1;
    });
    try {
      final pageResult = await _api.fetchHallItems(
        categoryId: _selectedCategory,
        search: _query,
        page: 1,
      );
      if (!mounted || token != _requestToken) return;
      setState(() {
        _items = pageResult.items;
        _total = pageResult.total;
        _page = 1;
        _loading = false;
      });
    } catch (error) {
      if (!mounted || token != _requestToken) return;
      setState(() {
        _error = displayError(error);
        _loading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loading || _loadingMore) return;
    final loaded = _items.length;
    if (_total > 0 && loaded >= _total) return;
    final nextPage = _page + 1;
    final token = _requestToken;
    setState(() { _loadingMore = true; });
    try {
      final pageResult = await _api.fetchHallItems(
        categoryId: _selectedCategory,
        search: _query,
        page: nextPage,
      );
      if (!mounted || token != _requestToken) return;
      final existing = _items.map((item) => item.wid).toSet();
      setState(() {
        _items = [
          ..._items,
          ...pageResult.items.where((item) => existing.add(item.wid)),
        ];
        _total = pageResult.total;
        _page = nextPage;
        _loadingMore = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() { _loadingMore = false; });
      showAppSnack(context, '加载更多失败：${displayError(error)}');
    }
  }

  void _selectCategory(String categoryId) {
    if (categoryId == _selectedCategory) return;
    _selectedCategory = categoryId;
    _refreshItemsOnly();
  }

  void _applySearch() {
    FocusScope.of(context).unfocus();
    final next = _searchController.text.trim();
    if (next == _query) {
      _refreshItemsOnly();
      return;
    }
    _query = next;
    _refreshItemsOnly();
  }

  void _clearSearch() {
    if (_searchController.text.isEmpty && _query.isEmpty) return;
    _searchController.clear();
    _query = '';
    _refreshItemsOnly();
  }

  @override
  Widget build(BuildContext context) {
    final hasMore = _items.isNotEmpty && (_total == 0 || _items.length < _total);
    return PageScrollView(
      onRefresh: _loadAll,
      children: [
        PageHeader(
          title: '办事大厅',
          subtitle: '查找校园服务事项，查看办事指南或跳转在线办理',
          trailing: !_loading && _error == null && _total > 0
              ? StatusPill(
                  label: '共 $_total 项',
                  icon: Icons.checklist_rounded,
                )
              : null,
        ),
        _SearchBar(
          controller: _searchController,
          onSubmitted: _applySearch,
          onClear: _clearSearch,
        ),
        const SizedBox(height: 12),
        if (_categories.isNotEmpty)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            child: Row(
              children: [
                _CategoryChip(
                  label: '全部',
                  selected: _selectedCategory.isEmpty,
                  onTap: () => _selectCategory(''),
                ),
                for (final category in _categories) ...[
                  const SizedBox(width: 8),
                  _CategoryChip(
                    label: category.name,
                    count: category.total,
                    selected: _selectedCategory == category.id,
                    onTap: () => _selectCategory(category.id),
                  ),
                ],
              ],
            ),
          ),
        const SizedBox(height: 16),
        if (_loading)
          const LoadingView(message: '正在加载办事大厅…')
        else if (_error != null)
          ErrorStateView(message: _error!, onRetry: _loadAll)
        else if (_items.isEmpty)
          EmptyStateView(
            title: _query.isNotEmpty ? '没有找到相关事项' : '该分类暂无事项',
            message: _query.isNotEmpty
                ? '可以尝试更换关键词或切换分类。'
                : '可以切换到其他分类查看。',
            icon: Icons.manage_search_rounded,
            action: _query.isNotEmpty
                ? OutlinedButton(
                    onPressed: _clearSearch,
                    child: const Text('清除搜索'),
                  )
                : null,
          )
        else ...[
          for (var i = 0; i < _items.length; i++) ...[
            _HallItemCard(
              item: _items[i],
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => HallDetailScreen(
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
          if (hasMore) ...[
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
                  : Text('加载更多（已显示 ${_items.length} / $_total）'),
            ),
          ] else
            Center(
              child: Text(
                '已显示全部 ${_items.length} 项',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
        ],
      ],
    );
  }
}

class _SearchBar extends StatelessWidget {
  const _SearchBar({
    required this.controller,
    required this.onSubmitted,
    required this.onClear,
  });

  final TextEditingController controller;
  final VoidCallback onSubmitted;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: controller,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => onSubmitted(),
            decoration: InputDecoration(
              hintText: '搜索服务事项，例如：成绩单、校园卡、教室借用',
              prefixIcon: const Icon(Icons.search_rounded, size: 21),
              suffixIcon: ValueListenableBuilder<TextEditingValue>(
                valueListenable: controller,
                builder: (context, value, _) {
                  if (value.text.isEmpty) return const SizedBox.shrink();
                  return IconButton(
                    tooltip: '清除',
                    onPressed: onClear,
                    icon: const Icon(Icons.close_rounded, size: 19),
                  );
                },
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        FilledButton(
          onPressed: onSubmitted,
          style: FilledButton.styleFrom(
            minimumSize: const Size(66, 48),
            padding: const EdgeInsets.symmetric(horizontal: 18),
          ),
          child: const Text('搜索'),
        ),
      ],
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.count,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return ChoiceChip(
      label: Text(count == null ? label : '$label ${count ?? ''}'.trim()),
      selected: selected,
      onSelected: (_) => onTap(),
      showCheckmark: false,
      labelStyle: TextStyle(
        fontSize: 13,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        color: selected ? palette.primary : palette.textSecondary,
      ),
    );
  }
}

class _HallItemCard extends StatelessWidget {
  const _HallItemCard({required this.item, required this.onTap});

  final HallItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    return Material(
      color: palette.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: palette.border),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _HallIcon(iconUrl: item.iconLink, size: 44),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        height: 1.4,
                      ),
                    ),
                    if (item.department.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        item.department,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(fontSize: 12.5),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 7,
                      runSpacing: 6,
                      children: [
                        if (item.onlineServiceType > 0)
                          const StatusPill(
                            label: '在线办理',
                            color: Color(0xFF0F7B6C),
                            icon: Icons.bolt_rounded,
                          ),
                        if (item.workGuide)
                          StatusPill(
                            label: '办事指南',
                            color: palette.primary,
                            icon: Icons.menu_book_outlined,
                          ),
                        if (!item.isAuthorized)
                          const StatusPill(
                            label: '需授权',
                            color: Color(0xFF9A5B13),
                          ),
                        if (item.visitCount > 0)
                          StatusPill(
                            label: '${item.visitCount} 次浏览',
                            color: const Color(0xFF5A6677),
                            icon: Icons.visibility_outlined,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                Icons.chevron_right_rounded,
                color: palette.textMuted,
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HallIcon extends StatelessWidget {
  const _HallIcon({required this.iconUrl, this.size = 44});

  final String iconUrl;
  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final fallback = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: palette.surfaceMuted,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(
        Icons.assignment_outlined,
        size: size * 0.5,
        color: palette.primary,
      ),
    );
    if (iconUrl.trim().isEmpty) return fallback;
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Image.network(
        iconUrl,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback,
      ),
    );
  }
}

class HallIcon extends StatelessWidget {
  const HallIcon({super.key, required this.iconUrl, this.size = 44});

  final String iconUrl;
  final double size;

  @override
  Widget build(BuildContext context) => _HallIcon(iconUrl: iconUrl, size: size);
}
