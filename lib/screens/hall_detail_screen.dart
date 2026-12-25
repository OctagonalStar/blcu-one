import 'package:material_ui/material_ui.dart';

import '../services/ehall_api.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

class HallDetailScreen extends StatefulWidget {
  const HallDetailScreen({
    super.key,
    required this.state,
    required this.item,
  });

  final AppState state;
  final HallItem item;

  @override
  State<HallDetailScreen> createState() => _HallDetailScreenState();
}

class _HallDetailScreenState extends State<HallDetailScreen> {
  late Future<HallDetail> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<HallDetail> _load() {
    return widget.state.ehall.fetchHallDetail(widget.item.wid);
  }

  void _retry() {
    setState(() { _future = _load(); });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('办事指南'),
        actions: [
          IconButton(
            tooltip: '在浏览器打开办事大厅',
            onPressed: () => openExternalUrl(
              context,
              'https://ehall.blcu.edu.cn/default/index.html#/hall',
            ),
            icon: const Icon(Icons.open_in_new_rounded, size: 20),
          ),
        ],
      ),
      body: FutureBuilder<HallDetail>(
        future: _future,
        builder: (context, snapshot) {
          final detail = snapshot.data;
          final name = detail?.itemName.isNotEmpty == true
              ? detail!.itemName
              : widget.item.name;
          return PageScrollView(
            children: [
              _HallHeader(item: widget.item, name: name),
              if (snapshot.connectionState == ConnectionState.waiting &&
                  !snapshot.hasData)
                const LoadingView(message: '正在加载办事指南…')
              else if (snapshot.hasError)
                SectionCard(
                  child: ErrorStateView(
                    title: '办事指南加载失败',
                    message: displayError(snapshot.error),
                    onRetry: _retry,
                  ),
                )
              else ...[
                if (detail!.baseInfos.isNotEmpty) ...[
                  SectionCard(
                    title: '基本信息',
                    child: _FieldList(fields: detail.baseInfos),
                  ),
                  const SizedBox(height: 14),
                ],
                if (detail.noticeSections.isNotEmpty) ...[
                  for (final field in detail.noticeSections) ...[
                    SectionCard(
                      title: field.name.isNotEmpty ? field.name : '办理说明',
                      subtitle: field.group.isNotEmpty &&
                              field.group != field.name
                          ? field.group
                          : null,
                      child: SelectableText(
                        field.value,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontSize: 14.5,
                              height: 1.75,
                            ),
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                ],
                if (detail.links.isNotEmpty)
                  SectionCard(
                    title: '在线办理',
                    subtitle: '将跳转至系统浏览器打开，并可能需要重新完成统一身份认证',
                    child: Column(
                      children: [
                        for (var i = 0; i < detail.links.length; i++) ...[
                          _ServiceLinkTile(
                            link: detail.links[i],
                            onTap: () =>
                                openExternalUrl(context, detail.links[i].url),
                          ),
                          if (i != detail.links.length - 1)
                            const SizedBox(height: 10),
                        ],
                      ],
                    ),
                  )
                else
                  SectionCard(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          size: 18,
                          color: context.palette.textSecondary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '该事项暂未提供可直接打开的在线办理链接，可在浏览器中前往办事大厅查看具体办理方式。',
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(color: context.palette.textSecondary),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
              if (snapshot.hasData && detail != null && detail.links.isNotEmpty) ...[
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  onPressed: () => openExternalUrl(
                    context,
                    'https://ehall.blcu.edu.cn/default/index.html#/hall',
                  ),
                  icon: const Icon(Icons.grid_view_rounded, size: 17),
                  label: const Text('在浏览器打开办事大厅'),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _HallHeader extends StatelessWidget {
  const _HallHeader({required this.item, required this.name});

  final HallItem item;
  final String name;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    return SectionCard(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _DetailIcon(iconUrl: item.iconLink, size: 54),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    height: 1.4,
                  ),
                ),
                if (item.department.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Text(
                    item.department,
                    style: theme.textTheme.bodySmall?.copyWith(fontSize: 13),
                  ),
                ],
                const SizedBox(height: 9),
                Wrap(
                  spacing: 7,
                  runSpacing: 6,
                  children: [
                    if (item.onlineServiceType > 0)
                      const StatusPill(
                        label: '支持在线办理',
                        color: Color(0xFF0F7B6C),
                        icon: Icons.bolt_rounded,
                      ),
                    if (item.workGuide)
                      StatusPill(
                        label: '提供办事指南',
                        color: palette.primary,
                        icon: Icons.menu_book_outlined,
                      ),
                    if (item.itemNumber.isNotEmpty)
                      StatusPill(
                        label: '事项编号 ${item.itemNumber}',
                        color: const Color(0xFF5A6677),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailIcon extends StatelessWidget {
  const _DetailIcon({required this.iconUrl, required this.size});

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
        borderRadius: BorderRadius.circular(14),
      ),
      child: Icon(
        Icons.assignment_outlined,
        size: size * 0.48,
        color: palette.primary,
      ),
    );
    if (iconUrl.trim().isEmpty) return fallback;
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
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

class _FieldList extends StatelessWidget {
  const _FieldList({required this.fields});

  final List<HallField> fields;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    final grouped = <String, List<HallField>>{};
    for (final field in fields) {
      final group = field.group.trim().isEmpty ? '基本信息' : field.group.trim();
      grouped.putIfAbsent(group, () => []).add(field);
    }
    final groupKeys = grouped.keys.toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var g = 0; g < groupKeys.length; g++) ...[
          if (g > 0) ...[
            const SizedBox(height: 12),
            const Divider(),
            const SizedBox(height: 12),
          ],
          if (groupKeys.length > 1)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                groupKeys[g],
                style: theme.textTheme.labelLarge?.copyWith(
                  color: palette.primary,
                ),
              ),
            ),
          for (var i = 0; i < grouped[groupKeys[g]]!.length; i++) ...[
            _FieldRow(field: grouped[groupKeys[g]]![i]),
            if (i != grouped[groupKeys[g]]!.length - 1) const Divider(height: 1),
          ],
        ],
      ],
    );
  }
}

class _FieldRow extends StatelessWidget {
  const _FieldRow({required this.field});

  final HallField field;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 102,
            child: Text(
              field.name,
              style: theme.textTheme.bodySmall?.copyWith(
                fontSize: 13,
                color: palette.textSecondary,
                fontWeight: FontWeight.w500,
                height: 1.6,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: SelectableText(
              field.value,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontSize: 14,
                height: 1.6,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ServiceLinkTile extends StatelessWidget {
  const _ServiceLinkTile({required this.link, required this.onTap});

  final HallServiceLink link;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    return Material(
      color: palette.surfaceAlt,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: palette.border),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: palette.surface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: palette.border),
                ),
                child: Icon(
                  Icons.bolt_rounded,
                  size: 19,
                  color: palette.primary,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      link.name.isEmpty ? '在线办理' : link.name,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (link.description.trim().isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        link.description,
                        style: theme.textTheme.bodySmall?.copyWith(fontSize: 12),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.open_in_new_rounded,
                size: 17,
                color: palette.primary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
