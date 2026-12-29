import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/network/cached_image.dart';
import '../../../../data/services/messenger_api.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/tokens/app_spacing.dart';
import '../../../../design/widgets/app_form.dart';
import '../../../../design/widgets/page_app_bar.dart';
import '../../../../design/widgets/page_parts.dart';
import '../../../../design/widgets/quiet_list.dart';
import '../../../../design/widgets/row_parts.dart';
import '../../../../design/widgets/settings_kit.dart';
import '../../../../design/widgets/skeleton.dart';
import '../../../../design/widgets/soft_search_field.dart';
import '../../../../domain/models/messenger_group.dart';
import '../../../../shared/widgets/avatar.dart';
import '../../data/network_reads.dart';
import '../../../../design/widgets/docked_panel.dart';

/// A person to send as a contact card.
class ContactShare {
  const ContactShare({required this.name, required this.phone});
  final String name, phone;
}

/// The number among what a network calls a person ("+98 912…", "@name", an email): null when it has none.
String? phoneOf(PersonRef p) {
  for (final i in p.identifiers) {
    final t = i.trim();
    if (RegExp(r'^\+?[\d\s().-]{6,}$').hasMatch(t) && t.replaceAll(RegExp(r'\D'), '').length >= 5) return t;
  }
  return null;
}

/// The "send a contact" page, the way Telegram's is: the person's own contacts on the network in a searchable A–Z list; tap one and
/// confirm. A person with no number on the network cannot be sent as a card, so is left out. A number can be typed in as well.
///
/// [how] is how the network takes it: '' as its own contact card, 'vcard' as a .vcf file, 'text' as the name and number.
Future<ContactShare?> pickContact(
  BuildContext context, {
  required MessengerApi api,
  required String platformId,
  required String platformName,
  required String login,
  String how = '',
}) => showPageOrDock<ContactShare>(
  context,
  (_) => ContactPickerPage(api: api, platformId: platformId, platformName: platformName, login: login, how: how),
);

class ContactPickerPage extends ConsumerStatefulWidget {
  const ContactPickerPage({
    super.key,
    required this.api,
    required this.platformId,
    required this.platformName,
    required this.login,
    this.how = '',
  });
  final MessengerApi api;
  final String platformId, platformName;
  final String login;
  final String how;

  @override
  ConsumerState<ContactPickerPage> createState() => _ContactPickerPageState();
}

class _ContactPickerPageState extends ConsumerState<ContactPickerPage> {
  final _query = TextEditingController();
  late final _contacts = networkContactsProvider((api: widget.api, platform: widget.platformId, login: widget.login));

  @override
  void initState() {
    super.initState();
    _query.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  static String _sortKey(String s) => s.trim().toLowerCase();

  static String _letter(String s) {
    final t = s.trim();
    if (t.isEmpty) return '#';
    final c = String.fromCharCode(t.runes.first).toUpperCase();
    return RegExp(r'[\p{L}]', unicode: true).hasMatch(c) ? c : '#';
  }

  /// How the contact arrives where contacts have no message of their own.
  String get _how => switch (widget.how) {
    'vcard' => context.l10n.contactAsVcard,
    'text' => context.l10n.contactAsText,
    _ => '',
  };

  Future<void> _choose(String name, String phone) async {
    final sent = await showAppForm<bool>(
      context,
      Builder(
        builder: (context) => AppFormFrame(
          title: context.l10n.contactConfirm,
          subtitle: _how,
          submit: context.l10n.send,
          onSubmit: () => Navigator.pop(context, true),
          children: [
            ListCard(
              children: [
                AppRow(
                  title: name,
                  titleLines: 2,
                  leading: AppAvatar(name),
                  subtitle: Text(phone, textDirection: TextDirection.ltr, style: AppRow.subtitleStyle(context)),
                ),
              ],
            ),
          ],
        ),
      ),
      maxWidth: 440,
    );
    if (sent == true && mounted) Navigator.pop(context, ContactShare(name: name, phone: phone));
  }

  Future<void> _byNumber() async {
    final typed = await askTexts(
      context,
      title: context.l10n.contactByNumber,
      text: _how,
      action: context.l10n.send,
      fields: [
        AskField(context.l10n.contactName, key: const ValueKey('contact-name'), capitals: TextCapitalization.words),
        AskField(
          context.l10n.contactPhone,
          key: const ValueKey('contact-phone'),
          keyboard: TextInputType.phone,
          code: true,
          check: (text) => text.replaceAll(RegExp(r'\D'), '').length < 5 ? context.l10n.thatIsNoPhoneNumber : null,
        ),
      ],
    );
    if (typed != null && mounted) Navigator.pop(context, ContactShare(name: typed.first, phone: typed.last));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final q = _query.text.trim().toLowerCase();
    final digits = q.replaceAll(RegExp(r'\D'), '');
    final contacts = ref.watch(_contacts);
    final all = [
      for (final p in contacts.value ?? const <PersonRef>[])
        if (phoneOf(p) case final phone?) (person: p, phone: phone),
    ]..sort((a, b) => _sortKey(a.person.label).compareTo(_sortKey(b.person.label)));
    final shown = [
      for (final c in all)
        if (q.isEmpty ||
            c.person.label.toLowerCase().contains(q) ||
            (digits.isNotEmpty && c.phone.replaceAll(RegExp(r'\D'), '').contains(digits)))
          c,
    ];
    final letters = <String, List<({PersonRef person, String phone})>>{};
    for (final c in shown) {
      (letters[_letter(c.person.label)] ??= []).add(c);
    }
    return Scaffold(
      appBar: PageAppBar(
        leading: BackButton(key: const ValueKey('contact-back'), onPressed: () => Navigator.maybePop(context)),
        title: Text(l10n.contactPickTitle),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(60),
          child: Padding(
            padding: context.insets(const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.sm)),
            child: SoftSearchField(
              key: const ValueKey('contact-search'),
              controller: _query,
              textInputAction: TextInputAction.search,
              hintText: l10n.contactSearchHint,
              trailing: q.isEmpty ? null : IconButton(icon: const Icon(AppIcons.close), onPressed: _query.clear),
            ),
          ),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: context.insets(const EdgeInsets.fromLTRB(16, 4, 16, 24)),
            children: [
              ListCard(
                children: [
                  QuietTile(
                    key: const ValueKey('contact-by-number'),
                    icon: AppIcons.userRoundPlus,
                    label: l10n.contactByNumber,
                    subtitle: l10n.contactByNumberSub,
                    onTap: _byNumber,
                  ),
                ],
              ),
              SizedBox(height: context.space(8)),
              if (contacts.isLoading)
                const SkeletonList(itemCount: 6, padding: EdgeInsets.zero)
              else if (contacts.hasError)
                SettingsError(l10n.contactLoadFailed, onRetry: () => ref.invalidate(_contacts))
              else if (shown.isEmpty)
                SettingsEmpty(
                  icon: AppIcons.person,
                  title: all.isEmpty ? l10n.contactNone(widget.platformName) : l10n.contactNoMatch,
                ),
              for (final MapEntry(key: letter, value: people) in letters.entries) ...[
                SectionTitle(letter),
                ListCard(children: [for (final c in people) _person(c)]),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _person(({PersonRef person, String phone}) c) => AppRow(
    key: ValueKey('contact-${c.person.id}'),
    title: c.person.label,
    leading: AppAvatar(c.person.label, size: 44, image: c.person.avatar.isEmpty ? null : _image(c.person.avatar)),
    // A number is read from left to right in every language.
    subtitle: Text(
      '\u2066${c.phone}\u2069',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: AppRow.subtitleStyle(context),
    ),
    onTap: () => _choose(c.person.label, c.phone),
  );

  ImageProvider? _image(String rel) {
    final url = widget.api.mediaUrl(rel);
    return url == null ? null : cachedNetworkImage(url, cacheWidth: 160);
  }
}
