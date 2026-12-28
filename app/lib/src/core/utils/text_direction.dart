import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart' show Bidi;

/// The way [text] itself is read, whatever the language of the app.
TextDirection textDirectionOf(String text) =>
    Bidi.detectRtlDirectionality(text) ? TextDirection.rtl : TextDirection.ltr;
