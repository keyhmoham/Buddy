import 'package:buddy/src/design/widgets/app_chip.dart';
import 'package:buddy/src/design/widgets/app_text_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// The field with [label] above it.
Finder fieldNamed(String label) => find.descendant(
  of: find.byWidgetPredicate((w) => w is AppTextField && w.label == label, description: 'field "$label"'),
  matching: find.byType(TextField),
);

/// The chip that says [text].
Finder chipNamed(String text) => find.widgetWithText(AppChip, text);
