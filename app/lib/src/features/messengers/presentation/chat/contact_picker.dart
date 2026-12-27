import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/network/cached_image.dart';
import '../../../../data/services/messenger_api.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/tokens/app_spacing.dart';
import '../../../../design/widgets/page_app_bar.dart';
import '../../../../design/widgets/page_tiles.dart';
import '../../../../domain/models/messenger_group.dart';
import '../../../../shared/widgets/avatar.dart';
import '../../data/network_reads.dart';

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
}) => Navigator.of(context).push<ContactShare>(
  MaterialPageRoute(
    builder: (_) =>
        ContactPickerPage(api: api, platformId: platformId, platformName: platformName, login: login, how: how),
  ),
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

  Future<void> _choose(String name, String phone) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) {
        final l10n = context.l10n;
        final scheme = Theme.of(context).colorScheme;
        final how = switch (widget.how) {
          'vcard' => l10n.contactAsVcard,
          'text' => l10n.contactAsText,
          _ => '',
        };
        return AlertDialog(
          title: Text(l10n.contactConfirm),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  AppAvatar(name),
                  SizedBox(width: context.space(AppSpacing.sm)),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: context.text.lead, fontWeight: context.weight(700)),
                        ),
                        Text(
                          phone,
                          textDirection: TextDirection.ltr,
                          style: TextStyle(color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (how.isNotEmpty)
                Padding(
                  padding: context.insets(const EdgeInsets.only(top: AppSpacing.sm)),
                  child: Text(
                    how,
                    style: TextStyle(fontSize: context.text.label, color: scheme.onSurfaceVariant),
                  ),
                ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.cancel)),
            FilledButton(
              key: const ValueKey('contact-confirm'),
              onPressed: () => Navigator.pop(context, true),
              child: Text(l10n.send),
            ),
          ],
        );
      },
    );
    if (ok == true && mounted) Navigator.pop(context, ContactShare(name: name, phone: phone));
  }

  Future<void> _byNumber() async {
    final r = await showDialog<ContactShare>(context: context, builder: (context) => const _NumberDialog());
    if (r != null && mounted) await _choose(r.name, r.phone);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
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
    final items = <Widget>[];
    String? letter;
    for (final c in shown) {
      final l = _letter(c.person.label);
      if (l != letter) {
        letter = l;
        items.add(
          Padding(
            padding: context.insetsDirectional(
              const EdgeInsetsDirectional.fromSTEB(AppSpacing.md, 14, AppSpacing.md, 4),
            ),
            child: Text(
              l,
              style: TextStyle(color: scheme.primary, fontWeight: context.weight(700), fontSize: context.text.label),
            ),
          ),
        );
      }
      items.add(
        InkWell(
          key: ValueKey('contact-${c.person.id}'),
          onTap: () => _choose(c.person.label, c.phone),
          child: Padding(
            padding: context.insets(const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 8)),
            child: Row(
              children: [
                AppAvatar(c.person.label, image: c.person.avatar.isEmpty ? null : _image(c.person.avatar)),
                SizedBox(width: context.space(AppSpacing.sm)),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        c.person.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: context.text.lead, fontWeight: context.weight(600)),
                      ),
                      SizedBox(height: context.space(2)),
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            c.phone,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: context.text.label, color: scheme.onSurfaceVariant),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
    return Scaffold(
      appBar: PageAppBar(
        leading: BackButton(key: const ValueKey('contact-back'), onPressed: () => Navigator.maybePop(context)),
        title: Text(l10n.contactPickTitle),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(60),
          child: Padding(
            padding: context.insets(const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.sm)),
            child: TextField(
              key: const ValueKey('contact-search'),
              controller: _query,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: l10n.contactSearchHint,
                prefixIcon: const Icon(AppIcons.search),
                suffixIcon: q.isEmpty ? null : IconButton(icon: const Icon(AppIcons.close), onPressed: _query.clear),
              ),
            ),
          ),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: context.insets(const EdgeInsets.only(bottom: AppSpacing.xl)),
            children: [
              ListTile(
                key: const ValueKey('contact-by-number'),
                leading: const IconTile(AppIcons.userRoundPlus),
                title: Text(
                  l10n.contactByNumber,
                  style: TextStyle(color: scheme.primary, fontWeight: context.weight(600)),
                ),
                subtitle: Text(l10n.contactByNumberSub),
                onTap: _byNumber,
              ),
              Divider(height: 1, color: scheme.outlineVariant),
              if (contacts.isLoading)
                Padding(
                  padding: context.insets(const EdgeInsets.all(AppSpacing.xl)),
                  child: const Center(child: CircularProgressIndicator(strokeWidth: 2)),
                ),
              if (!contacts.isLoading && contacts.hasError)
                Padding(
                  padding: context.insets(const EdgeInsets.all(AppSpacing.lg)),
                  child: Column(
                    children: [
                      Text(
                        l10n.contactLoadFailed,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: scheme.onSurfaceVariant),
                      ),
                      TextButton(onPressed: () => ref.invalidate(_contacts), child: Text(l10n.retry)),
                    ],
                  ),
                ),
              if (contacts.hasValue && !contacts.isLoading && all.isEmpty)
                Padding(
                  padding: context.insets(const EdgeInsets.all(AppSpacing.lg)),
                  child: Text(
                    l10n.contactNone(widget.platformName),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                ),
              if (all.isNotEmpty && shown.isEmpty)
                Padding(
                  padding: context.insets(const EdgeInsets.all(AppSpacing.lg)),
                  child: Text(
                    l10n.contactNoMatch,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                ),
              ...items,
            ],
          ),
        ),
      ),
    );
  }

  ImageProvider? _image(String rel) {
    final url = widget.api.mediaUrl(rel);
    return url == null ? null : cachedNetworkImage(url, cacheWidth: 160);
  }
}

/// A name and a number typed in.
class _NumberDialog extends StatefulWidget {
  const _NumberDialog();
  @override
  State<_NumberDialog> createState() => _NumberDialogState();
}

class _NumberDialogState extends State<_NumberDialog> {
  final _name = TextEditingController(), _phone = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final valid = _name.text.trim().isNotEmpty && _phone.text.replaceAll(RegExp(r'\D'), '').length >= 5;
    return AlertDialog(
      title: Text(context.l10n.contactByNumber),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            key: const ValueKey('contact-name'),
            controller: _name,
            autofocus: true,
            onChanged: (_) => setState(() {}),
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(labelText: context.l10n.contactName),
          ),
          SizedBox(height: context.space(8)),
          TextField(
            key: const ValueKey('contact-phone'),
            controller: _phone,
            onChanged: (_) => setState(() {}),
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(labelText: context.l10n.contactPhone),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(context.l10n.cancel)),
        FilledButton(
          key: const ValueKey('contact-send'),
          onPressed: valid
              ? () => Navigator.pop(context, ContactShare(name: _name.text.trim(), phone: _phone.text.trim()))
              : null,
          child: Text(context.l10n.send),
        ),
      ],
    );
  }
}
