import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/l10n/l10n.dart';
import '../../design/theme/style_context.dart';

/// Where the legal and help pages (app/landing) are for an app with no web address of its own.
const siteUrl = 'https://tooti.site';

/// The address of the page [name] (`privacy`, `terms` or `support`) in [language]. On the web it is the
/// copy of the site the app itself came from; elsewhere the public one.
Uri legalPage(String name, String language) {
  final at = kIsWeb ? Uri.base.resolve('/$name') : Uri.parse('$siteUrl/$name');
  return Uri(
    scheme: at.scheme,
    host: at.host,
    port: at.hasPort ? at.port : null,
    path: at.path,
    query: language == 'en' ? 'lang=en' : null,
  );
}

/// Privacy, terms and support: the links a person must be able to reach, signed in or not.
class LegalLinkRow extends StatelessWidget {
  const LegalLinkRow({super.key});

  @override
  Widget build(BuildContext context) {
    final language = Localizations.localeOf(context).languageCode;
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: context.space(16),
      children: [
        for (final (name, label) in [
          ('privacy', context.l10n.privacy),
          ('terms', context.l10n.termsOfUse),
          ('support', context.l10n.support),
        ])
          TextButton(
            onPressed: () =>
                unawaited(launchUrl(legalPage(name, language), mode: LaunchMode.externalApplication)),
            child: Text(label),
          ),
      ],
    );
  }
}
