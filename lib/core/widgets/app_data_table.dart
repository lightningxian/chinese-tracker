import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'app_card.dart';
import 'responsive_card_grid.dart';

/// Column spec for [AppDataTable]. `width` fixes the column; when null the
/// column flexes with [flex]. The parent owns sort state and receives the
/// column [id] via `onSort`.
class AppTableColumn<T> {
  const AppTableColumn({
    required this.id,
    required this.label,
    required this.cell,
    this.width,
    this.flex = 1,
    this.sortable = false,
    this.alignment = Alignment.centerLeft,
  });

  final String id;
  final String label;
  final double? width;
  final int flex;
  final bool sortable;
  final Alignment alignment;
  final Widget Function(T row) cell;
}

/// Shared data table extracted from the admin Users tab: navy-tinted header
/// with sortable cells, striped rows with bottom borders, wrapped in a
/// zero-padding [AppCard]. Below [mobileBreakpoint] (based on **available**
/// width, not the full window — important with the sidebar), or when the
/// columns do not fit even at their narrow size, it renders
/// [mobileCardBuilder] cards in a [ResponsiveCardGrid] instead.
///
/// Give [rowKey], [selectedKeys] and [onSelectionChanged] to add a checkbox
/// column: the header box ticks or clears every row shown, a row box toggles
/// that row. The parent owns the set, so bulk actions can read it. Cards on
/// narrow screens carry no checkbox.
class AppDataTable<T> extends StatelessWidget {
  const AppDataTable({
    super.key,
    required this.rows,
    required this.columns,
    required this.mobileCardBuilder,
    this.sortColumnId,
    this.sortAscending = true,
    this.onSort,
    this.onRowTap,
    this.mobileBreakpoint = 720,
    this.rowKey,
    this.selectedKeys = const {},
    this.onSelectionChanged,
    this.empty,
  }) : assert(
          onSelectionChanged == null || rowKey != null,
          'rowKey is needed to track which rows are selected',
        );

  final List<T> rows;
  final List<AppTableColumn<T>> columns;
  final String? sortColumnId;
  final bool sortAscending;
  final void Function(String columnId)? onSort;
  final void Function(T row)? onRowTap;
  final Widget Function(T row) mobileCardBuilder;
  final double mobileBreakpoint;

  /// Stable id of a row, used for [selectedKeys].
  final String Function(T row)? rowKey;
  final Set<String> selectedKeys;
  final ValueChanged<Set<String>>? onSelectionChanged;

  /// Owner 2026-12-07: with no rows, the table keeps its header and shows
  /// this under it (phones show it alone). Null = an empty table body.
  final Widget? empty;

  bool get _selectable => onSelectionChanged != null;

  /// Minimum width of a flex column at the normal size.
  static const _flexColumnMinWidth = 160.0;
  static const _checkboxColumnWidth = 44.0;

  /// Owner 2026-12-14: on a smaller window the columns get narrower, and
  /// below that the cards show, so the buttons on the right are never cut.
  static const _tightFlexMinWidth = 100.0;
  static const _tightFactor = 0.8;
  static const _rowPadding = 4.0;

  /// The buttons column keeps its width, a column of 108 or less too, and no
  /// other goes under 96, so a status word stays in one piece.
  double _columnWidth(AppTableColumn<T> column, bool tight) {
    final width = column.width!;
    if (!tight || column.id == 'actions' || width <= 108) return width;
    return math.max(96, width * _tightFactor);
  }

  double _minTableWidth(bool tight) {
    var total = (_selectable ? _checkboxColumnWidth : 0.0) + 2 * _rowPadding;
    for (final column in columns) {
      total += (column.width == null
              ? (tight ? _tightFlexMinWidth : _flexColumnMinWidth)
              : _columnWidth(column, tight)) +
          _cellPadding(tight).horizontal;
    }
    return total;
  }

  bool _isSelected(T row) => selectedKeys.contains(rowKey!(row));

  void _toggleRow(T row) {
    final key = rowKey!(row);
    final next = {...selectedKeys};
    if (!next.remove(key)) next.add(key);
    onSelectionChanged!(next);
  }

  /// Header box: ticks every visible row, or clears them all when every
  /// visible row is already ticked.
  void _toggleAll() {
    final visible = {for (final row in rows) rowKey!(row)};
    final allTicked =
        visible.isNotEmpty && visible.every(selectedKeys.contains);
    final next = {...selectedKeys};
    if (allTicked) {
      next.removeAll(visible);
    } else {
      next.addAll(visible);
    }
    onSelectionChanged!(next);
  }

  Widget _headerCheckbox() {
    final visible = [for (final row in rows) rowKey!(row)];
    final ticked = visible.where(selectedKeys.contains).length;
    return SizedBox(
      width: _checkboxColumnWidth,
      child: Checkbox(
        value: visible.isEmpty || ticked == 0
            ? false
            : ticked == visible.length
                ? true
                : null,
        tristate: true,
        onChanged: visible.isEmpty ? null : (_) => _toggleAll(),
        visualDensity: VisualDensity.compact,
      ),
    );
  }

  Widget _rowCheckbox(T row) {
    return SizedBox(
      width: _checkboxColumnWidth,
      child: Checkbox(
        value: _isSelected(row),
        onChanged: (_) => _toggleRow(row),
        visualDensity: VisualDensity.compact,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Prefer the parent's max width (content pane). Fall back to the
        // window only when the parent gives an unbounded constraint.
        final available = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        // No sideways scrolling: when even the narrow columns do not fit,
        // the cards show everything, buttons included.
        final isWide = available >= mobileBreakpoint &&
            available >= _minTableWidth(true);

        if (!isWide) {
          if (rows.isEmpty && empty != null) return empty!;
          return ResponsiveCardGrid(
            width: available,
            children: [for (final row in rows) mobileCardBuilder(row)],
          );
        }

        return _desktopTable(available < _minTableWidth(false));
      },
    );
  }

  Widget _desktopTable(bool tight) {
    return AppCard(
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Column(
          children: [
            _headerRow(tight),
            if (rows.isEmpty && empty != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: empty!,
              ),
            ...rows.asMap().entries.map(
                  (entry) => _dataRow(entry.value,
                      striped: entry.key.isOdd, tight: tight),
                ),
          ],
        ),
      ),
    );
  }

  /// Side padding inside every cell; the column line sits between cells.
  static EdgeInsets _cellPadding(bool tight) =>
      EdgeInsets.symmetric(horizontal: tight ? 8 : 12);

  Widget _headerRow(bool tight) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: _rowPadding, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.navy.withValues(alpha: 0.05),
        border: Border(
          bottom: BorderSide(color: AppColors.tableLine, width: 1.5),
        ),
      ),
      child: Row(
        children: [
          if (_selectable) _headerCheckbox(),
          for (var i = 0; i < columns.length; i++)
            _wrapCell(columns[i], _headerCell(columns[i]),
                first: i == 0, tight: tight),
        ],
      ),
    );
  }

  Widget _headerCell(AppTableColumn<T> column) {
    if (!column.sortable || onSort == null) {
      return _aligned(
        column.alignment,
        Text(
          column.label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: AppColors.textSecondary,
          ),
        ),
      );
    }

    final active = column.id == sortColumnId;
    return InkWell(
      onTap: () => onSort!(column.id),
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
        child: Row(
          children: [
            Expanded(
              child: Align(
                alignment: column.alignment,
                child: Text(
                  column.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: active ? AppColors.navy : AppColors.textSecondary,
                  ),
                ),
              ),
            ),
            Icon(
              active
                  ? (sortAscending
                      ? Icons.arrow_upward_rounded
                      : Icons.arrow_downward_rounded)
                  : Icons.unfold_more_rounded,
              size: 14,
              color: active ? AppColors.navy : AppColors.textSecondary,
            ),
          ],
        ),
      ),
    );
  }

  Widget _dataRow(T row, {required bool striped, required bool tight}) {
    final selected = _selectable && _isSelected(row);
    final content = Container(
      padding: const EdgeInsets.symmetric(horizontal: _rowPadding, vertical: 14),
      decoration: BoxDecoration(
        color: selected
            ? AppColors.navy.withValues(alpha: 0.08)
            : striped
                ? AppColors.surface.withValues(alpha: 0.55)
                : AppColors.card,
        border: Border(bottom: BorderSide(color: AppColors.tableLine)),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (_selectable) _rowCheckbox(row),
            for (var i = 0; i < columns.length; i++)
              _wrapCell(
                columns[i],
                // Avoid wrapping every cell in [Align] — that loosens width
                // constraints and breaks cells that use [Expanded] (e.g. Name).
                _aligned(columns[i].alignment, columns[i].cell(row)),
                first: i == 0,
                tight: tight,
              ),
          ],
        ),
      ),
    );

    if (onRowTap == null) return content;
    return InkWell(onTap: () => onRowTap!(row), child: content);
  }

  /// Only apply [Align] when the cell shouldn't stretch (right/center).
  /// Left-aligned cells keep tight width so [Expanded] inside them works.
  Widget _aligned(Alignment alignment, Widget child) {
    if (alignment == Alignment.centerLeft) return child;
    return Align(alignment: alignment, child: child);
  }

  /// Pads the cell and draws the column line on its left (not on the first
  /// column). The line spans the row height thanks to [IntrinsicHeight].
  Widget _wrapCell(AppTableColumn<T> column, Widget child,
      {required bool first, required bool tight}) {
    final cell = Container(
      padding: _cellPadding(tight),
      decoration: first
          ? null
          : BoxDecoration(
              border: Border(left: BorderSide(color: AppColors.tableLine)),
            ),
      child: child,
    );
    if (column.width != null) {
      // `width` is the content width; the padding comes on top so icon
      // buttons and short labels keep the room they were given.
      return SizedBox(
          width: _columnWidth(column, tight) + _cellPadding(tight).horizontal,
          child: cell);
    }
    return Expanded(flex: column.flex, child: cell);
  }
}
