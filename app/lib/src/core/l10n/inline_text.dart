import 'package:flutter/widgets.dart';

/// Inline English / Persian copy for the Explore page (the page's strings
/// are new, so they live beside it instead of in the shared .arb files).
String exploreText(BuildContext context, String en, String fa) =>
    Localizations.localeOf(context).languageCode == 'fa' ? fa : en;
