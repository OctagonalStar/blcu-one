import 'package:material_ui/material_ui.dart';

import '../services/jwxt_api.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/html_table_view.dart';

class AcademicScreen extends StatelessWidget {
  const AcademicScreen({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final insets = pageInsetsFor(width);
    final palette = context.palette;
    return DefaultTabController(
      length: 5,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(insets.left, 20, insets.right, 0),
            child: PageHeader(
              title: '教务系统',
              subtitle: '选课、选课结果、成绩、考务与学籍信息',
              trailing: const StatusPill(
                label: 'URP 教务',
                icon: Icons.school_outlined,
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: insets.left),
            child: Container(
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(13),
                border: Border.all(color: palette.border),
              ),
              clipBehavior: Clip.antiAlias,
              child: TabBar(
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                dividerColor: Colors.transparent,
                indicatorSize: TabBarIndicatorSize.tab,
                indicator: BoxDecoration(
                  color: palette.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(9),
                ),
                indicatorPadding: const EdgeInsets.all(4),
                labelColor: palette.primary,
                unselectedLabelColor: palette.textSecondary,
                labelStyle: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  fontFamilyFallback: AppTheme.fontFallbacks,
                ),
                unselectedLabelStyle: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  fontFamilyFallback: AppTheme.fontFallbacks,
                ),
                labelPadding: const EdgeInsets.symmetric(horizontal: 14),
                tabs: const [
                  Tab(height: 42, text: '选课'),
                  Tab(height: 42, text: '选课结果'),
                  Tab(height: 42, text: '成绩'),
                  Tab(height: 42, text: '考务'),
                  Tab(height: 42, text: '学籍'),
                ],
              ),
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [
                _SelectionTab(state: state),
                _SelectedTab(state: state),
                _GradesTab(state: state),
                _ExamTab(state: state),
                _InfoTab(state: state),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TabScrollView extends StatelessWidget {
  const _TabScrollView({
    required this.children,
    this.onRefresh,
  });

  final List<Widget> children;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final list = ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: pageInsetsFor(width).copyWith(top: 14),
      children: children,
    );
    if (onRefresh == null) return list;
    return RefreshIndicator(onRefresh: onRefresh!, child: list);
  }
}

class _SelectionTab extends StatefulWidget {
  const _SelectionTab({required this.state});

  final AppState state;

  @override
  State<_SelectionTab> createState() => _SelectionTabState();
}

class _SelectionTabState extends State<_SelectionTab>
    with AutomaticKeepAliveClientMixin {
  SelectionSource _source = selectionSources.first;
  List<SelectionCourse> _items = const [];
  int _page = 1;
  int _totalPages = 1;
  bool _loading = true;
  String? _error;
  String _message = '';
  String? _submittingKcId;
  int _requestToken = 0;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({int? page}) async {
    final targetPage = page ?? _page;
    final source = _source;
    final token = ++_requestToken;
    setState(() {
      _loading = true;
      _error = null;
      _message = '';
      _items = const [];
      _page = targetPage;
    });
    try {
      final result = await widget.state.jwxt.fetchSelectionCourses(
        source,
        page: targetPage,
      );
      if (!mounted || token != _requestToken) return;
      setState(() {
        _items = result.items;
        _page = result.currentPage;
        _totalPages = result.totalPages;
        _message = result.message;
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

  void _selectSource(SelectionSource source) {
    if (source.key == _source.key) return;
    _source = source;
    _load(page: 1);
  }

  Future<void> _confirmEnroll(SelectionCourse course) async {
    if (_submittingKcId != null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('确认选课'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                course.kcm,
                style: Theme.of(dialogContext)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(
                '课程号 ${course.kch} · 课序号 ${course.kxh} · 教师 ${course.teacher.isEmpty ? '—' : course.teacher}',
                style: Theme.of(dialogContext).textTheme.bodyMedium,
              ),
              const SizedBox(height: 10),
              Text(
                '本次操作会向教务系统正式提交选课请求，最终结果以教务系统返回为准。',
                style: Theme.of(dialogContext).textTheme.bodySmall,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('确认选课'),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) return;

    setState(() { _submittingKcId = course.kcId; });
    try {
      final message = await widget.state.jwxt.enrollCourse(
        source: _source,
        course: course,
      );
      if (!mounted) return;
      await _showResultDialog(context, '选课结果', message);
      if (!mounted) return;
      setState(() { _submittingKcId = null; });
      await _load();
    } catch (error) {
      if (!mounted) return;
      setState(() { _submittingKcId = null; });
      await _showResultDialog(context, '选课失败', displayError(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return _TabScrollView(
      onRefresh: _load,
      children: [
        _SourceSelector(
          selected: _source,
          onSelected: _selectSource,
          onRefresh: _loading ? null : () => _load(),
        ),
        const SizedBox(height: 12),
        const _AcademicNotice(
          icon: Icons.info_outline_rounded,
          text: '选课提交会直接写入教务系统，请核对课程、时间与课余量。未显示复选框或课余量为 0 的课程不可选。',
        ),
        const SizedBox(height: 14),
        if (_loading)
          const LoadingView(message: '正在加载选课列表…')
        else if (_error != null)
          ErrorStateView(
            message: _error!,
            onRetry: () => _load(),
          )
        else if (_items.isEmpty)
          EmptyStateView(
            title: '暂无可选课程',
            message: _message.isNotEmpty
                ? _message
                : '该分类当前没有课程，或当前账号暂无可用选课名额。',
            icon: Icons.event_available_outlined,
            action: OutlinedButton(
              onPressed: () => _load(),
              child: const Text('重新加载'),
            ),
          )
        else ...[
          LayoutBuilder(
            builder: (context, constraints) {
              final twoColumns = constraints.maxWidth >= 900;
              const gap = 12.0;
              final cardWidth = twoColumns
                  ? (constraints.maxWidth - gap) / 2
                  : constraints.maxWidth;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final course in _items)
                    SizedBox(
                      width: cardWidth,
                      child: _CourseCard(
                        course: course,
                        busy: _submittingKcId == course.kcId,
                        disabled: _submittingKcId != null,
                        onEnroll: () => _confirmEnroll(course),
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          _Pager(
            page: _page,
            totalPages: _totalPages < 1 ? 1 : _totalPages,
            onPrevious: _page > 1 ? () => _load(page: _page - 1) : null,
            onNext: _page < _totalPages ? () => _load(page: _page + 1) : null,
          ),
        ],
      ],
    );
  }
}

class _SourceSelector extends StatelessWidget {
  const _SourceSelector({
    required this.selected,
    required this.onSelected,
    this.onRefresh,
  });

  final SelectionSource selected;
  final ValueChanged<SelectionSource> onSelected;
  final VoidCallback? onRefresh;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Row(
      children: [
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            child: Row(
              children: [
                for (final source in selectionSources) ...[
                  ChoiceChip(
                    label: Text(source.label),
                    selected: source.key == selected.key,
                    onSelected: (_) => onSelected(source),
                    showCheckmark: false,
                    labelStyle: TextStyle(
                      fontSize: 13,
                      fontWeight: source.key == selected.key
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: source.key == selected.key
                          ? palette.primary
                          : palette.textSecondary,
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(width: 4),
        IconButton(
          tooltip: '刷新',
          onPressed: onRefresh,
          icon: const Icon(Icons.refresh_rounded, size: 21),
        ),
      ],
    );
  }
}

class _Pager extends StatelessWidget {
  const _Pager({
    required this.page,
    required this.totalPages,
    required this.onPrevious,
    required this.onNext,
  });

  final int page;
  final int totalPages;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        OutlinedButton.icon(
          onPressed: onPrevious,
          icon: const Icon(Icons.chevron_left_rounded, size: 18),
          label: const Text('上一页'),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Text(
            '第 $page / $totalPages 页',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ),
        OutlinedButton.icon(
          onPressed: onNext,
          icon: const Icon(Icons.chevron_right_rounded, size: 18),
          label: const Text('下一页'),
        ),
      ],
    );
  }
}

class _CourseCard extends StatelessWidget {
  const _CourseCard({
    required this.course,
    required this.busy,
    required this.disabled,
    required this.onEnroll,
  });

  final SelectionCourse course;
  final bool busy;
  final bool disabled;
  final VoidCallback onEnroll;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    final scheduleParts = <String>[
      if (course.weeks.isNotEmpty) '周次 ${course.weeks}',
      if (course.weekday.isNotEmpty) course.weekday,
      if (course.periods.isNotEmpty) '第 ${course.periods} 节',
      if (course.sessions.isNotEmpty) '${course.sessions} 节',
    ];
    final location = [course.campus, course.building, course.classroom]
        .where((value) => value.trim().isNotEmpty)
        .join(' ');
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: course.selectable
              ? palette.border
              : palette.border.withValues(alpha: 0.65),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  course.kcm.isEmpty ? '未命名课程' : course.kcm,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    height: 1.45,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (course.credit.isNotEmpty)
                StatusPill(
                  label: '${course.credit} 学分',
                  color: palette.primary,
                ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _MetaText(icon: Icons.tag_rounded, text: course.kch),
              _MetaText(
                icon: Icons.numbers_rounded,
                text: '课序号 ${course.kxh.isEmpty ? '—' : course.kxh}',
              ),
              _MetaText(
                icon: Icons.person_outline_rounded,
                text: course.teacher.isEmpty ? '教师待定' : course.teacher,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (course.attribute.isNotEmpty)
                StatusPill(label: course.attribute, color: palette.neutral),
              if (course.examType.isNotEmpty)
                StatusPill(label: course.examType, color: palette.neutral),
              if (course.group.isNotEmpty)
                StatusPill(label: course.group, color: palette.neutral),
              if (course.mode.isNotEmpty)
                StatusPill(label: course.mode, color: palette.primary),
              if (course.remaining.isNotEmpty)
                StatusPill(
                  label: '课余量 ${course.remaining}',
                  color: course.selectable
                      ? palette.success
                      : palette.danger,
                ),
            ],
          ),
          if (scheduleParts.isNotEmpty || location.isNotEmpty) ...[
            const SizedBox(height: 10),
            _IconLine(
              icon: Icons.schedule_rounded,
              text: scheduleParts.join(' · '),
            ),
            if (location.isNotEmpty) ...[
              const SizedBox(height: 4),
              _IconLine(
                icon: Icons.location_on_outlined,
                text: location,
              ),
            ],
          ],
          if (course.restriction.trim().isNotEmpty) ...[
            const SizedBox(height: 7),
            _IconLine(
              icon: Icons.info_outline_rounded,
              text: course.restriction,
              color: palette.warningText,
            ),
          ],
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              onPressed: course.selectable && !disabled ? onEnroll : null,
              style: FilledButton.styleFrom(
                minimumSize: const Size(98, 40),
                padding: const EdgeInsets.symmetric(horizontal: 14),
              ),
              icon: busy
                  ? SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: theme.colorScheme.onPrimary,
                      ),
                    )
                  : Icon(
                      course.selectable
                          ? Icons.add_circle_outline_rounded
                          : Icons.block_rounded,
                      size: 17,
                    ),
              label: Text(
                busy
                    ? '提交中'
                    : course.selectable
                        ? '选课'
                        : '不可选',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MetaText extends StatelessWidget {
  const _MetaText({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: palette.textSecondary),
        const SizedBox(width: 4),
        Text(
          text,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontSize: 12.5,
                color: palette.textSecondary,
              ),
        ),
      ],
    );
  }
}

class _IconLine extends StatelessWidget {
  const _IconLine({required this.icon, required this.text, this.color});

  final IconData icon;
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final effective = color ?? context.palette.textSecondary;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(icon, size: 14, color: effective),
        ),
        const SizedBox(width: 5),
        Expanded(
          child: Text(
            text,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontSize: 12.5,
                  color: effective,
                  height: 1.5,
                ),
          ),
        ),
      ],
    );
  }
}

class _AcademicNotice extends StatelessWidget {
  const _AcademicNotice({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: palette.infoBg,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: palette.infoBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 17, color: palette.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: palette.infoText,
                    fontSize: 12.5,
                    height: 1.55,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SelectedData {
  const _SelectedData({required this.selected, required this.withdraw});

  final JwxtTablePage selected;
  final WithdrawPage withdraw;
}

class _SelectedTab extends StatefulWidget {
  const _SelectedTab({required this.state});

  final AppState state;

  @override
  State<_SelectedTab> createState() => _SelectedTabState();
}

class _SelectedTabState extends State<_SelectedTab>
    with AutomaticKeepAliveClientMixin {
  late Future<_SelectedData> _future;
  String? _busyUri;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_SelectedData> _load() async {
    final jwxt = widget.state.jwxt;
    final selected = await jwxt.fetchSelectedCourses();
    final withdraw = await jwxt.fetchWithdrawPage();
    return _SelectedData(selected: selected, withdraw: withdraw);
  }

  void _reload() {
    setState(() { _future = _load(); });
  }

  Future<void> _refresh() async {
    _reload();
    try {
      await _future;
    } catch (_) {
      // Error state is displayed by FutureBuilder.
    }
  }

  Future<void> _withdraw(WithdrawAction action) async {
    if (_busyUri != null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final palette = dialogContext.palette;
        return AlertDialog(
          title: const Text('确认退课'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (action.rowText.isNotEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: palette.surfaceMuted,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Text(
                    action.rowText,
                    maxLines: 5,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(dialogContext).textTheme.bodySmall?.copyWith(
                          color: palette.textPrimary,
                        ),
                  ),
                ),
              if (action.message.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  action.message,
                  style: Theme.of(dialogContext).textTheme.bodySmall,
                ),
              ],
              const SizedBox(height: 10),
              Text(
                '退课会立即提交到教务系统，操作不可撤销，请确认无误后继续。',
                style: Theme.of(dialogContext).textTheme.bodySmall,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: palette.danger,
              ),
              child: const Text('确认退课'),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) return;
    setState(() { _busyUri = action.uri; });
    try {
      final message = await widget.state.jwxt.withdrawCourse(action);
      if (!mounted) return;
      await _showResultDialog(context, '退课结果', message);
      if (!mounted) return;
      setState(() { _busyUri = null; });
      _reload();
    } catch (error) {
      if (!mounted) return;
      setState(() { _busyUri = null; });
      await _showResultDialog(context, '退课失败', displayError(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return _TabScrollView(
      onRefresh: _refresh,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '已选课程与退课调整',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ),
            IconButton(
              tooltip: '刷新',
              onPressed: _refresh,
              icon: const Icon(Icons.refresh_rounded, size: 21),
            ),
          ],
        ),
        const SizedBox(height: 6),
        const _AcademicNotice(
          icon: Icons.warning_amber_rounded,
          text: '退课操作会直接提交到教务系统且不可撤销，请确认课程后再操作。',
        ),
        const SizedBox(height: 14),
        FutureBuilder<_SelectedData>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting &&
                !snapshot.hasData) {
              return const LoadingView(message: '正在加载已选课程…');
            }
            if (snapshot.hasError) {
              return ErrorStateView(
                message: displayError(snapshot.error),
                onRetry: _reload,
              );
            }
            final data = snapshot.data;
            if (data == null) {
              return const EmptyStateView(title: '暂无已选课程数据');
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SectionCard(
                  title: '已选课程',
                  subtitle: '来自教务系统课表网格',
                  child: data.selected.tables.isNotEmpty
                      ? HtmlTablesColumn(tables: data.selected.tables)
                      : EmptyStateView(
                          title: '暂无已选课程',
                          message: _shortPageText(data.selected),
                          icon: Icons.checklist_rounded,
                        ),
                ),
                const SizedBox(height: 14),
                SectionCard(
                  title: '已选课程调整',
                  subtitle: data.withdraw.actions.isNotEmpty
                      ? '选择需要退课的课程，提交前会再次确认'
                      : '退课列表',
                  child: data.withdraw.actions.isNotEmpty
                      ? Column(
                          children: [
                            for (var i = 0;
                                i < data.withdraw.actions.length;
                                i++) ...[
                              _WithdrawActionCard(
                                action: data.withdraw.actions[i],
                                busy: _busyUri == data.withdraw.actions[i].uri,
                                disabled: _busyUri != null,
                                onTap: () =>
                                    _withdraw(data.withdraw.actions[i]),
                              ),
                              if (i != data.withdraw.actions.length - 1)
                                const SizedBox(height: 10),
                            ],
                          ],
                        )
                      : data.withdraw.tables.isNotEmpty
                          ? HtmlTablesColumn(tables: data.withdraw.tables)
                          : EmptyStateView(
                              title: '暂无可退课程',
                              message: _shortText(data.withdraw.message),
                              icon: Icons.inbox_outlined,
                            ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _WithdrawActionCard extends StatelessWidget {
  const _WithdrawActionCard({
    required this.action,
    required this.busy,
    required this.disabled,
    required this.onTap,
  });

  final WithdrawAction action;
  final bool busy;
  final bool disabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.surfaceAlt,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  action.message.isNotEmpty ? action.message : '退课操作',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    height: 1.5,
                  ),
                ),
                if (action.rowText.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    action.rowText,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(fontSize: 12.5),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          OutlinedButton(
            onPressed: disabled ? null : onTap,
            style: OutlinedButton.styleFrom(
              foregroundColor: palette.danger,
              side: BorderSide(color: palette.dangerBorder),
              minimumSize: const Size(76, 38),
              padding: const EdgeInsets.symmetric(horizontal: 12),
            ),
            child: busy
                ? const SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('退课'),
          ),
        ],
      ),
    );
  }
}

class _GradeKind {
  const _GradeKind(this.label, this.emptyTitle);

  final String label;
  final String emptyTitle;
}

const _gradeKinds = [
  _GradeKind('本学期成绩', '本学期暂无成绩'),
  _GradeKind('历年成绩', '暂无历年成绩'),
  _GradeKind('不及格成绩', '暂无不及格记录'),
];

class _GradesTab extends StatefulWidget {
  const _GradesTab({required this.state});

  final AppState state;

  @override
  State<_GradesTab> createState() => _GradesTabState();
}

class _GradesTabState extends State<_GradesTab>
    with AutomaticKeepAliveClientMixin {
  int _selected = 0;
  late Future<JwxtTablePage> _future;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _future = _load(0);
  }

  Future<JwxtTablePage> _load(int index) {
    switch (index) {
      case 0:
        return widget.state.jwxt.fetchCurrentSemesterGrades();
      case 1:
        return widget.state.jwxt.fetchAllGrades();
      default:
        return widget.state.jwxt.fetchFailedGrades();
    }
  }

  void _select(int index) {
    if (index == _selected) return;
    setState(() {
      _selected = index;
      _future = _load(index);
    });
  }

  void _reload() {
    setState(() { _future = _load(_selected); });
  }

  Future<void> _refresh() async {
    _reload();
    try {
      await _future;
    } catch (_) {
      // Error state is displayed by FutureBuilder.
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final palette = context.palette;
    return _TabScrollView(
      onRefresh: _refresh,
      children: [
        Row(
          children: [
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                child: Row(
                  children: [
                    for (var i = 0; i < _gradeKinds.length; i++) ...[
                      ChoiceChip(
                        label: Text(_gradeKinds[i].label),
                        selected: _selected == i,
                        onSelected: (_) => _select(i),
                        showCheckmark: false,
                        labelStyle: TextStyle(
                          fontSize: 13,
                          fontWeight: _selected == i
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: _selected == i
                              ? palette.primary
                              : palette.textSecondary,
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ],
                ),
              ),
            ),
            IconButton(
              tooltip: '刷新',
              onPressed: _refresh,
              icon: const Icon(Icons.refresh_rounded, size: 21),
            ),
          ],
        ),
        const SizedBox(height: 12),
        const _AcademicNotice(
          icon: Icons.verified_outlined,
          text: '成绩数据直接读取自教务系统页面，最终成绩以学校教务部门记录为准。',
        ),
        const SizedBox(height: 14),
        FutureBuilder<JwxtTablePage>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting &&
                !snapshot.hasData) {
              return const LoadingView(message: '正在加载成绩…');
            }
            if (snapshot.hasError) {
              return ErrorStateView(
                message: displayError(snapshot.error),
                onRetry: _reload,
              );
            }
            final page = snapshot.data;
            if (page == null) {
              return const EmptyStateView(title: '暂无成绩数据');
            }
            return _JwxtTableCard(
              page: page,
              emptyTitle: _gradeKinds[_selected].emptyTitle,
              emptyIcon: Icons.grade_outlined,
            );
          },
        ),
      ],
    );
  }
}

class _ExamTab extends StatefulWidget {
  const _ExamTab({required this.state});

  final AppState state;

  @override
  State<_ExamTab> createState() => _ExamTabState();
}

class _ExamTabState extends State<_ExamTab>
    with AutomaticKeepAliveClientMixin {
  late Future<JwxtExamDiscovery> _future;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _future = widget.state.jwxt.discoverExamSections();
  }

  void _reload() {
    setState(() { _future = widget.state.jwxt.discoverExamSections(); });
  }

  Future<void> _refresh() async {
    _reload();
    try {
      await _future;
    } catch (_) {
      // Error state is displayed by FutureBuilder.
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return _TabScrollView(
      onRefresh: _refresh,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '考务查看',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            IconButton(
              tooltip: '刷新',
              onPressed: _refresh,
              icon: const Icon(Icons.refresh_rounded, size: 21),
            ),
          ],
        ),
        const SizedBox(height: 12),
        const _AcademicNotice(
          icon: Icons.event_note_rounded,
          text: '考务入口根据当前账号的教务系统菜单动态发现。如果学校未在菜单中开放考试安排，本页会明确提示，不会伪造查询结果。',
        ),
        const SizedBox(height: 14),
        FutureBuilder<JwxtExamDiscovery>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting &&
                !snapshot.hasData) {
              return const LoadingView(message: '正在检查教务系统考务菜单…');
            }
            if (snapshot.hasError) {
              return ErrorStateView(
                message: displayError(snapshot.error),
                onRetry: _reload,
              );
            }
            final discovery = snapshot.data;
            if (discovery == null) {
              return const EmptyStateView(title: '暂无考务数据');
            }
            if (discovery.examMenus.isEmpty) {
              return const EmptyStateView(
                title: '教务系统未开放独立的考务查询菜单',
                message: '已读取当前账号的教务系统菜单，但没有找到名称包含“考试”“考务”或“准考证”的入口。考试安排可能由学院或课程教师另行通知。',
                icon: Icons.event_busy_rounded,
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: StatusPill(
                      label: '发现 ${discovery.examMenus.length} 个考务入口',
                      color: context.palette.primary,
                      icon: Icons.event_available_rounded,
                    ),
                  ),
                ),
                for (final section in discovery.sections) ...[
                  SectionCard(
                    title: section.menu.name,
                    child: section.tables.isNotEmpty
                        ? HtmlTablesColumn(tables: section.tables)
                        : EmptyStateView(
                            title: '该考务页面暂无可展示的表格',
                            message: _shortText(
                              section.message.isNotEmpty
                                  ? section.message
                                  : section.plainText,
                            ),
                            icon: Icons.table_rows_outlined,
                          ),
                  ),
                  const SizedBox(height: 14),
                ],
              ],
            );
          },
        ),
      ],
    );
  }
}

class _InfoTab extends StatefulWidget {
  const _InfoTab({required this.state});

  final AppState state;

  @override
  State<_InfoTab> createState() => _InfoTabState();
}

class _InfoTabState extends State<_InfoTab>
    with AutomaticKeepAliveClientMixin {
  late Future<JwxtTablePage> _future;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _future = widget.state.jwxt.fetchStudentInfo();
  }

  void _reload() {
    setState(() { _future = widget.state.jwxt.fetchStudentInfo(); });
  }

  Future<void> _refresh() async {
    _reload();
    try {
      await _future;
    } catch (_) {
      // Error state is displayed by FutureBuilder.
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return _TabScrollView(
      onRefresh: _refresh,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '学籍信息',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            IconButton(
              tooltip: '刷新',
              onPressed: _refresh,
              icon: const Icon(Icons.refresh_rounded, size: 21),
            ),
          ],
        ),
        const SizedBox(height: 12),
        const _AcademicNotice(
          icon: Icons.badge_outlined,
          text: '学籍信息读取自教务系统学籍查询页面，仅用于本人查看。',
        ),
        const SizedBox(height: 14),
        FutureBuilder<JwxtTablePage>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting &&
                !snapshot.hasData) {
              return const LoadingView(message: '正在加载学籍信息…');
            }
            if (snapshot.hasError) {
              return ErrorStateView(
                message: displayError(snapshot.error),
                onRetry: _reload,
              );
            }
            final page = snapshot.data;
            if (page == null) {
              return const EmptyStateView(title: '暂无学籍数据');
            }
            return _JwxtTableCard(
              page: page,
              emptyTitle: '未获取到学籍信息',
              emptyIcon: Icons.person_search_outlined,
            );
          },
        ),
      ],
    );
  }
}

class _JwxtTableCard extends StatelessWidget {
  const _JwxtTableCard({
    required this.page,
    required this.emptyTitle,
    required this.emptyIcon,
  });

  final JwxtTablePage page;
  final String emptyTitle;
  final IconData emptyIcon;

  @override
  Widget build(BuildContext context) {
    if (page.tables.isEmpty) {
      return EmptyStateView(
        title: emptyTitle,
        message: _shortPageText(page),
        icon: emptyIcon,
      );
    }
    return SectionCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (page.message.trim().isNotEmpty) ...[
            Text(
              page.message,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 10),
          ],
          HtmlTablesColumn(tables: page.tables),
        ],
      ),
    );
  }
}

String _shortPageText(JwxtTablePage page) => _shortText(
      page.message.trim().isNotEmpty ? page.message : page.plainText,
    );

String _shortText(String input) {
  final text = input.trim();
  if (text.isEmpty) return '';
  return text.length <= 240 ? text : '${text.substring(0, 240)}…';
}

Future<void> _showResultDialog(
  BuildContext context,
  String title,
  String message,
) async {
  await showDialog<void>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        title: Text(title),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: SelectableText(
            message.isEmpty ? '教务系统未返回提示信息。' : message,
            style: Theme.of(dialogContext).textTheme.bodyMedium?.copyWith(
                  height: 1.65,
                ),
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('知道了'),
          ),
        ],
      );
    },
  );
}
