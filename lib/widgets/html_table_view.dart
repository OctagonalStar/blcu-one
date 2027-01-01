import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../utils/html_tables.dart';

class HtmlTableView extends StatelessWidget {
  const HtmlTableView({
    super.key,
    required this.table,
    this.cellMaxWidth = 260,
    this.enableRecordCards = true,
  });

  final ParsedTable table;
  final double cellMaxWidth;
  final bool enableRecordCards;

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

    // Wide tables are unreadable when squeezed into a narrow viewport, so each
    // record becomes a stacked card below the compact breakpoint.
    if (enableRecordCards &&
        columns >= 3 &&
        MediaQuery.sizeOf(context).width < 600) {
      return _RecordCards(header: header, rows: rows, columns: columns);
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
                    child: Text(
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

class _RecordCards extends StatelessWidget {
  const _RecordCards({
    required this.header,
    required this.rows,
    required this.columns,
  });

  final List<String>? header;
  final List<List<String>> rows;
  final int columns;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    final labels = header ?? const <String>[];
    final hasLabels = labels.any((label) => label.trim().isNotEmpty);
    final visibleRows =
        rows.where((row) => row.join().trim().isNotEmpty).toList();
    if (visibleRows.isEmpty) return const SizedBox.shrink();

    String cell(List<String> row, int index) {
      if (index >= row.length) return '';
      final text = row[index].trim();
      return text == '—' ? '' : text;
    }

    String label(int index) =>
        index < labels.length ? labels[index].trim() : '';

    // A row is a caption such as `本学期成绩查询列表` when it repeats the same
    // text across columns, which is how a fully spanned cell is expanded.
    bool isCaption(List<String> row) {
      final values = [
        for (var c = 0; c < columns; c++) cell(row, c),
      ].where((value) => value.isNotEmpty).toSet();
      return values.length == 1;
    }

    // The column holding the most CJK text is usually the record subject, so
    // it becomes the card heading. Counting CJK characters rather than total
    // length keeps a Chinese course name ahead of its longer English name.
    var titleColumn = 0;
    var titleScore = -1;
    var titleLength = 0;
    for (var c = 0; c < columns; c++) {
      var cjkCount = 0;
      var length = 0;
      for (final row in visibleRows) {
        final text = cell(row, c);
        length += text.length;
        for (final rune in text.runes) {
          if (rune >= 0x4E00 && rune <= 0x9FFF) cjkCount++;
        }
      }
      if (cjkCount > titleScore ||
          (cjkCount == titleScore && length > titleLength)) {
        titleScore = cjkCount;
        titleLength = length;
        titleColumn = c;
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < visibleRows.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          if (isCaption(visibleRows[i]))
            Text(
              cell(visibleRows[i], 0),
              style: theme.textTheme.bodySmall?.copyWith(
                fontSize: 12.5,
                color: palette.textSecondary,
              ),
            )
          else
            Container(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
              decoration: BoxDecoration(
                color: palette.surface,
                border: Border.all(color: palette.border),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (cell(visibleRows[i], titleColumn).isNotEmpty) ...[
                    Text(
                      cell(visibleRows[i], titleColumn),
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 6),
                  ],
                  for (var c = 0; c < columns; c++)
                    if (c != titleColumn && cell(visibleRows[i], c).isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: hasLabels && label(c).isNotEmpty
                            ? Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  SizedBox(
                                    width: 76,
                                    child: Text(
                                      label(c),
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                        fontSize: 12.5,
                                        color: palette.textSecondary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      cell(visibleRows[i], c),
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                        fontSize: 13,
                                        height: 1.45,
                                      ),
                                    ),
                                  ),
                                ],
                              )
                            : Text(
                                cell(visibleRows[i], c),
                                style: theme.textTheme.bodySmall?.copyWith(
                                  fontSize: 13,
                                  height: 1.45,
                                ),
                              ),
                      ),
                ],
              ),
            ),
        ],
      ],
    );
  }
}

class HtmlTablesColumn extends StatelessWidget {
  const HtmlTablesColumn({
    super.key,
    required this.tables,
    this.spacing = 14,
    this.enableRecordCards = true,
  });

  final List<ParsedTable> tables;
  final double spacing;
  final bool enableRecordCards;

  @override
  Widget build(BuildContext context) {
    if (tables.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < tables.length; i++) ...[
          if (i > 0) SizedBox(height: spacing),
          HtmlTableView(table: tables[i], enableRecordCards: enableRecordCards),
        ],
      ],
    );
  }
}
