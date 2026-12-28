import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/context_extensions.dart';
import '../../../design/theme/shapes.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/theme_roles.dart';
import '../../../design/widgets/soft_card.dart';
import '../../../domain/models/messenger_login.dart';
import 'login/login_tutorials.dart';

/// How to do the step in front of the person, in numbered lines; folds away once it is known.
class TutorialCard extends StatefulWidget {
  const TutorialCard({super.key, required this.tutorial, this.open = true});
  final LoginTutorial tutorial;

  /// Whether it starts unfolded (a sign-in window explains itself, so there it starts folded).
  final bool open;
  @override
  State<TutorialCard> createState() => _TutorialCardState();
}

class _TutorialCardState extends State<TutorialCard> {
  late bool _open = widget.open;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final t = widget.tutorial;
    return Container(
      decoration: ShapeDecoration(
        color: scheme.surfaceContainerHigh,
        shape: context.style.shapeOf(context.corners(16)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            key: const ValueKey('tutorial-toggle'),
            customBorder: context.style.shapeOf(context.corners(16)),
            onTap: () => setState(() => _open = !_open),
            child: Padding(
              padding: context.insets(const EdgeInsets.fromLTRB(14, 12, 10, 12)),
              child: Row(
                children: [
                  Icon(AppIcons.circleQuestionMark, size: context.iconSize(20), color: scheme.primary),
                  SizedBox(width: context.space(10)),
                  Expanded(
                    child: Text(
                      t.title,
                      style: TextStyle(fontWeight: context.weight(600), fontSize: context.text.body),
                    ),
                  ),
                  Icon(_open ? AppIcons.chevronUp : AppIcons.chevronDown, color: scheme.onSurfaceVariant),
                ],
              ),
            ),
          ),
          if (_open)
            Padding(
              padding: context.insets(const EdgeInsets.fromLTRB(14, 0, 14, 14)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < t.steps.length; i++)
                    Padding(
                      padding: context.insets(const EdgeInsets.only(bottom: 8)),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 22,
                            child: Text(
                              '${i + 1}.',
                              style: TextStyle(color: scheme.primary, fontWeight: context.weight(600)),
                            ),
                          ),
                          Expanded(
                            child: Text(t.steps[i], style: TextStyle(fontSize: context.text.label, height: 1.4)),
                          ),
                        ],
                      ),
                    ),
                  if (t.note != null)
                    Text(
                      t.note!,
                      style: TextStyle(fontSize: context.text.label, height: 1.4, color: scheme.onSurfaceVariant),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class Spinner extends StatelessWidget {
  const Spinner({super.key});
  @override
  Widget build(BuildContext context) =>
      const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2));
}

class Waiting extends StatelessWidget {
  const Waiting({super.key});
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      const Spinner(),
      SizedBox(width: context.space(10)),
      Text(context.l10n.waitingForYou, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
    ],
  );
}

class Unsupported extends StatelessWidget {
  const Unsupported(this.message, {super.key});
  final String message;
  @override
  Widget build(BuildContext context) => SoftCard(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(AppIcons.info, color: Theme.of(context).colorScheme.onSurfaceVariant),
        SizedBox(width: context.space(10)),
        Expanded(
          child: Text(message, style: TextStyle(fontSize: context.text.label, height: 1.4)),
        ),
      ],
    ),
  );
}

/// Opens [url] in the person's browser, or copies it where nothing opens it.
Future<void> openOutside(BuildContext context, String url) async {
  final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  if (!ok) {
    await Clipboard.setData(ClipboardData(text: url));
    if (context.mounted) context.showMessage(context.l10n.theAddressWasCopiedOpenIt);
  }
}

/// A network that signs in on its own web page. A web page cannot read another
/// site's cookies, so the person signs in on that site and pastes what the
/// browser shows for the request (the same thing mautrix's own login accepts).
class CookiesStep extends StatefulWidget {
  const CookiesStep({
    super.key,
    required this.platformName,
    required this.cookies,
    required this.problem,
    required this.busy,
    required this.onSubmit,
  });
  final String platformName;
  final LoginCookies? cookies;
  final String? problem;
  final bool busy;
  final void Function(String pasted) onSubmit;

  @override
  State<CookiesStep> createState() => _CookiesStepState();
}

class _CookiesStepState extends State<CookiesStep> {
  final _paste = TextEditingController();

  @override
  void dispose() {
    _paste.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.cookies;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    if (c == null) return Unsupported(context.l10n.thisSignInStepDidNot);
    final needed = [
      for (final f in c.fields)
        if (f.required) f.id,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(context.l10n.signsInOnItsOwnWeb(widget.platformName), style: text.bodyMedium),
        SizedBox(height: context.space(10)),
        _num('1', appL10n.data('Open this page in a private (incognito) window and sign in.')),
        Row(
          children: [
            FilledButton.tonalIcon(
              key: const ValueKey('open-signin-page'),
              onPressed: () => openOutside(context, c.url),
              icon: Icon(AppIcons.externalLink, size: context.iconSize(18)),
              label: Text(context.l10n.openTheSignInPage),
            ),
            SizedBox(width: context.space(8)),
            IconButton(
              tooltip: context.l10n.copyTheAddress,
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: c.url));
                if (context.mounted) context.showMessage(context.l10n.addressCopied);
              },
              icon: const Icon(AppIcons.copy),
            ),
          ],
        ),
        SizedBox(height: context.space(8)),
        _num(
          '2',
          appL10n.data(
            'Open the browser\'s developer tools (F12), go to Network and reload the page. Right-click the request for the page you signed in to, then Copy → Copy as cURL (bash).',
          ),
        ),
        _num(
          '3',
          inLanguage(
            'Paste it below. A JSON object with ${needed.isEmpty ? 'the values' : needed.join(', ')} works too.',
            'آن را پایین بچسبانید. یک شیء JSON با ${needed.isEmpty ? 'مقدارها' : needed.join('، ')} هم پذیرفته است.',
          ),
        ),
        if (c.jsRequired)
          Padding(
            padding: context.insets(const EdgeInsets.only(top: 8)),
            child: Text(context.l10n.thisNetworkAlsoNeedsAScript, style: TextStyle(color: scheme.error)),
          ),
        SizedBox(height: context.space(10)),
        TextField(
          key: const ValueKey('cookie-paste'),
          controller: _paste,
          minLines: 3,
          maxLines: 6,
          autocorrect: false,
          enableSuggestions: false,
          style: TextStyle(fontFamily: 'monospace', fontSize: context.text.small),
          decoration: InputDecoration(
            border: const OutlineInputBorder(),
            hintText: context.l10n.curlHttpsHCookie,
            errorText: widget.problem,
            errorMaxLines: 4,
          ),
        ),
        SizedBox(height: context.space(6)),
        Text(context.l10n.whatYouPasteIsSentTo, style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
        SizedBox(height: context.space(10)),
        FilledButton(
          key: const ValueKey('cookie-submit'),
          onPressed: widget.busy ? null : () => widget.onSubmit(_paste.text),
          child: widget.busy ? const Spinner() : Text(context.l10n.continueLabel2),
        ),
      ],
    );
  }

  Widget _num(String n, String t) => Padding(
    padding: context.insets(const EdgeInsets.only(bottom: 6)),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 22,
          height: 22,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: ThemeRoles.wellFill(context), shape: BoxShape.circle),
          child: Text(
            n,
            style: TextStyle(
              fontSize: context.text.small,
              fontWeight: context.weight(700),
              color: ThemeRoles.wellInk(context),
            ),
          ),
        ),
        SizedBox(width: context.space(8)),
        Expanded(child: Text(t)),
      ],
    ),
  );
}
