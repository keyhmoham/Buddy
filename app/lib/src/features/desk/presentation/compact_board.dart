import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../design/theme/shapes.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_shape.dart';

/// A widget's cells on the board.
class BoardSpan {
  const BoardSpan(this.columns, this.rows);
  final int columns;
  final int rows;
}

/// Where a widget sits: its top-left cell and its span.
class BoardSlot {
  const BoardSlot(this.column, this.row, this.span);
  final int column;
  final int row;
  final BoardSpan span;
}

/// The cells of a widget of [size] and [shape] on a board [columns] wide.
BoardSpan boardSpan(String size, String shape, int columns) {
  if (shape == 'circle' || size == 'small') return const BoardSpan(1, 1);
  final wide = math.min(2, columns);
  return size == 'large' ? BoardSpan(wide, 2) : BoardSpan(wide, 1);
}

/// Packs widgets of [spans], in order, each at the first free cells that
/// fit it (row by row, left to right) — a home screen's dense grid.
List<BoardSlot> packBoard(List<BoardSpan> spans, int columns) {
  final taken = <int, Set<int>>{};
  bool free(int col, int row, BoardSpan s) {
    if (col + s.columns > columns) return false;
    for (var r = row; r < row + s.rows; r++) {
      for (var c = col; c < col + s.columns; c++) {
        if (taken[r]?.contains(c) ?? false) return false;
      }
    }
    return true;
  }

  final out = <BoardSlot>[];
  for (final s in spans) {
    var row = 0;
    while (true) {
      final col = [
        for (var c = 0; c < columns; c++) c,
      ].firstWhere((c) => free(c, row, s), orElse: () => -1);
      if (col >= 0) {
        for (var r = row; r < row + s.rows; r++) {
          for (var c = col; c < col + s.columns; c++) {
            (taken[r] ??= {}).add(c);
          }
        }
        out.add(BoardSlot(col, row, s));
        break;
      }
      row++;
    }
  }
  return out;
}

/// The outline of a widget of [shape].
ShapeBorder boardShape(BuildContext context, String shape) => switch (shape) {
  'squircle' => const ContinuousRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(999)),
  ),
  'pill' => const StadiumBorder(),
  'circle' => const CircleBorder(),
  'leaf' => const RoundedRectangleBorder(
    borderRadius: BorderRadiusDirectional.only(
      topStart: Radius.circular(999),
      bottomEnd: Radius.circular(999),
      topEnd: Radius.circular(12),
      bottomStart: Radius.circular(12),
    ),
  ),
  _ => context.style.shapeOf(context.corners(AppShape.card)),
};
