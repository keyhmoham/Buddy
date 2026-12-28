import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../design/customization/app_style.dart';
import '../../design/theme/style_context.dart';

/// A link out of the app (Glama's licence asks that listings are linked).
class ExternalLink extends StatelessWidget {
  const ExternalLink({super.key, required this.url, required this.label});
  final String url, label;

  @override
  Widget build(BuildContext context) => Semantics(
    link: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        final uri = Uri.tryParse(url);
        if (uri != null && uri.hasScheme) {
          unawaited(launchUrl(uri, mode: LaunchMode.externalApplication));
        }
      },
      child: Padding(
        padding: context.insets(const EdgeInsets.symmetric(vertical: 4)),
        child: Text(
          label,
          style: TextStyle(fontSize: context.text.small, color: context.palette.accentText),
        ),
      ),
    ),
  );
}
