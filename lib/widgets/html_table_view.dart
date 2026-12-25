import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../utils/html_tables.dart';

class HtmlTableView extends StatelessWidget {
  const HtmlTableView({
    super.key,
    required this.table,
    this.cellMaxWidth = 260,
  });

  final ParsedTable table;
  final double cellMaxWidth;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final header = table.header;
    final rows = table.rows;
    if (header == null && rows.isEmpty) {
      return const SizedBox.shrink();
    }
    var columns = header?.length ?? 0;
    for (final row in rows) {
      if (row.length > columns) columns = row.length;
    }
    if (columns == 0) return const SizedBox.shrink();

    if (header == null && columns == 2) {
      return _KeyValueTable(rows: rows);
    }

    final headerRow = header == null
        ? null
        : _buildTableRow(
            context,
            header,
            columns,
            isHeader: true,
            striped: false,
          );

    final bodyRows = <TableRow>[];
    for (var i = 0; i < rows.length; i++) {
      bodyRows.add(
        _buildTableRow(
          context,
          rows[i],
          columns,
          isHeader: false,
          striped: i.isOdd,
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: palette.border),
        borderRadius: BorderRadius.circular(12),
      ),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Table(
          defaultColumnWidth: const IntrinsicColumnWidth(),
          defaultVerticalAlignment: TableCellVerticalAlignment.middle,
          border: TableBorder(
            horizontalInside: BorderSide(color: palette.border, width: 0.7),
            verticalInside: BorderSide(color: palette.border, width: 0.7),
          ),
          children: [
            ?headerRow,
            ...bodyRows,
          ],
        ),
      ),
    );
  }

  TableRow _buildTableRow(
    BuildContext context,
    List<String> cells,
    int columns, {
    required bool isHeader,
    required bool striped,
  }) {
    final theme = Theme.of(context);
    final palette = context.palette;
    return TableRow(
      decoration: BoxDecoration(
        color: isHeader
            ? palette.tableHeader
            : striped
                ? palette.tableStripe
                : palette.surface,
      ),
      children: [
        for (var i = 0; i < columns; i++)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minWidth: isHeader ? 54 : 42,
                maxWidth: cellMaxWidth,
              ),
              child: Text(
                i < cells.length && cells[i].trim().isNotEmpty
                    ? cells[i].trim()
                    : '—',
                softWrap: true,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontSize: isHeader ? 12.5 : 13,
                  fontWeight: isHeader ? FontWeight.w700 : FontWeight.w400,
                  color: isHeader
                      ? palette.textPrimary
                      : palette.textPrimary.withValues(alpha: 0.9),
                  height: 1.45,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _KeyValueTable extends StatelessWidget {
  const _KeyValueTable({required this.rows});

  final List<List<String>> rows;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    final visibleRows = rows
        .where((row) => row.length >= 2 && row.join().trim().isNotEmpty)
        .toList();
    if (visibleRows.isEmpty) return const SizedBox.shrink();
    final labelWidth = math.min(130.0, MediaQuery.sizeOf(context).width * 0.32);
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: palette.border),
        borderRadius: BorderRadius.circular(12),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < visibleRows.length; i++)
            Container(
              decoration: BoxDecoration(
                color: i.isOdd ? palette.tableStripe : palette.surface,
                border: i == visibleRows.length - 1
                    ? null
                    : Border(
                        bottom: BorderSide(color: palette.border, width: 0.7),
                      ),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: labelWidth,
                    child: Text(
                      visibleRows[i][0].trim(),
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontSize: 13,
                        color: palette.textSecondary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: SelectableText(
                      visibleRows[i].sublist(1).join(' ').trim(),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontSize: 13.5,
                      ),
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

class HtmlTablesColumn extends StatelessWidget {
  const HtmlTablesColumn({
    super.key,
    required this.tables,
    this.spacing = 14,
  });

  final List<ParsedTable> tables;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    if (tables.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < tables.length; i++) ...[
          if (i > 0) SizedBox(height: spacing),
          HtmlTableView(table: tables[i]),
        ],
      ],
    );
  }
}
