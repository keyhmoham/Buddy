import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/network/cached_image.dart';
import '../../../../data/services/messenger_api.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/tokens/app_spacing.dart';
import '../../../../design/widgets/app_form.dart';
import '../../../../domain/models/gateway_exception.dart';
import '../../../../domain/models/messenger_group.dart';
import '../../../../domain/models/messenger_login.dart';
import '../../../../shared/widgets/avatar.dart';
import '../../data/network_reads.dart';

/// Who a person adds to a group: people of one network, found through that network's bridge.
/// A person is found by typing who they are (a phone number, a username: what the network
/// uses) or picked from the network's own contacts where the bridge offers them.
///
/// Returns the people picked, or null when the sheet was closed.
Future<List<PersonRef>?> showPeoplePicker(
  BuildContext context, {
  required MessengerApi api,
  required MessengerPlatform platform,
  required String login,
  Set<String> exclude = const {},
  String title = 'Add people',
  String action = 'Add',
  bool needMxid = false,
}) => showAppForm<List<PersonRef>>(
  context,
  PeoplePicker(
    api: api,
    platform: platform,
    login: login,
    exclude: exclude,
    title: title,
    action: action,
    needMxid: needMxid,
  ),
);

class PeoplePicker extends ConsumerStatefulWidget {
  const PeoplePicker({
    super.key,
    required this.api,
    required this.platform,
    required this.login,
    this.exclude = const {},
    this.title = 'Add people',
    this.action = 'Add',
    this.needMxid = false,
  });
  final MessengerApi api;
  final MessengerPlatform platform;
  final String login;

  /// People already in: their ids are not offered.
  final Set<String> exclude;
  final String title;
  final String action;

  /// Adding to an existing group needs the person's Matrix user; creating one needs only their id.
  final bool needMxid;

  @override
  ConsumerState<PeoplePicker> createState() => _PeoplePickerState();
}

class _PeoplePickerState extends ConsumerState<PeoplePicker> {
  final _query = TextEditingController();
  final Map<String, PersonRef> _picked = {};
  List<PersonRef> _found = const [];
  bool _finding = false;
  String _error = '';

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

  bool _offered(PersonRef p) =>
      !widget.exclude.contains(p.id) && !widget.exclude.contains(p.mxid) && (!widget.needMxid || p.mxid.isNotEmpty);

  Future<void> _find() async {
    final q = _query.text.trim();
    if (q.isEmpty || _finding) return;
    setState(() {
      _finding = true;
      _error = '';
      _found = const [];
    });
    List<PersonRef> out = const [];
    try {
      out = await widget.api.searchPeople(widget.platform.id, widget.login, q);
    } catch (_) {
      // A network with no search: the person is looked up by exactly what was typed.
    }
    if (out.isEmpty) {
      try {
        out = [await widget.api.resolvePerson(widget.platform.id, widget.login, q)];
      } on GatewayException catch (e) {
        _error = e.code == 'M_NOT_FOUND' || e.status == 404
            ? appL10n.noOneOnIsCalledThat(widget.platform.name)
            : e.message;
      }
    }
    if (!mounted) return;
    setState(() {
      _found = out.where(_offered).toList();
      if (out.isNotEmpty && _found.isEmpty) _error = context.l10n.theyAreAlreadyInOrCannot;
      _finding = false;
    });
  }

  void _toggle(PersonRef p) => setState(() => _picked.containsKey(p.id) ? _picked.remove(p.id) : _picked[p.id] = p);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final q = _query.text.trim().toLowerCase();
    // Not every network has a list of contacts; people are then found by what they are called.
    final read = ref.watch(
      networkContactsProvider((api: widget.api, platform: widget.platform.id, login: widget.login)),
    );
    final contacts = read.value ?? const <PersonRef>[];
    final shownContacts = [
      for (final c in contacts)
        if (_offered(c) &&
            (q.isEmpty || c.label.toLowerCase().contains(q) || c.identifiers.any((i) => i.toLowerCase().contains(q))))
          c,
    ];
    final hint = widget.platform.startChat.hint;
    return AppFormFrame(
      icon: AppIcons.userRoundPlus,
      title: context.l10n.data(widget.title),
      subtitle: context.l10n.peopleOn(widget.platform.name),
      submit: _picked.isEmpty
          ? context.l10n.data(widget.action)
          : '${context.l10n.data(widget.action)} ${_picked.length}',
      onSubmit: _picked.isEmpty ? null : () => Navigator.pop(context, _picked.values.toList()),
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const ValueKey('people-query'),
                    controller: _query,
                    autofocus: true,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => _find(),
                    decoration: InputDecoration(
                      hintText: hint.isEmpty ? context.l10n.namePhoneNumberOrUsername : hint,
                      prefixIcon: const Icon(AppIcons.search),
                    ),
                  ),
                ),
                SizedBox(width: context.space(AppSpacing.xs)),
                FilledButton.tonal(
                  key: const ValueKey('people-find'),
                  onPressed: q.isEmpty || _finding ? null : _find,
                  child: _finding
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : Text(context.l10n.find),
                ),
              ],
            ),
            if (_error.isNotEmpty)
              Padding(
                padding: context.insets(const EdgeInsets.only(top: AppSpacing.xs)),
                child: Text(
                  _error,
                  key: const ValueKey('people-error'),
                  style: TextStyle(color: scheme.error, fontSize: context.text.label),
                ),
              ),
          ],
        ),
        if (_picked.isNotEmpty)
          Wrap(
            spacing: context.space(AppSpacing.xs),
            runSpacing: context.space(AppSpacing.xs),
            children: [
              for (final p in _picked.values)
                InputChip(key: ValueKey('picked-${p.id}'), label: Text(p.label), onDeleted: () => _toggle(p)),
            ],
          ),
        if (_found.isNotEmpty) _section(context, context.l10n.found, _found),
        if (read.isLoading)
          Center(
            child: Padding(
              padding: context.insets(const EdgeInsets.all(AppSpacing.sm)),
              child: const CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
        if (shownContacts.isNotEmpty) _section(context, context.l10n.contacts, shownContacts.take(60).toList()),
        if (!read.isLoading && contacts.isEmpty && _found.isEmpty && _error.isEmpty)
          Text(
            context.l10n.typeWhoToAddAndPress,
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: context.text.label),
          ),
      ],
    );
  }

  Widget _section(BuildContext context, String title, List<PersonRef> people) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: context.insets(const EdgeInsets.only(bottom: 4)),
          child: Text(
            title,
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontWeight: context.weight(700),
              fontSize: context.text.label,
            ),
          ),
        ),
        for (final p in people)
          CheckboxListTile(
            key: ValueKey('person-${p.id}'),
            contentPadding: EdgeInsets.zero,
            value: _picked.containsKey(p.id),
            onChanged: (_) => _toggle(p),
            controlAffinity: ListTileControlAffinity.trailing,
            secondary: AppAvatar(p.label, size: 36, image: p.avatar.isEmpty ? null : _image(p.avatar)),
            title: Text(p.label, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: p.identifiers.isEmpty
                ? null
                : Text(p.identifiers.first, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
      ],
    );
  }

  ImageProvider? _image(String rel) {
    final url = widget.api.mediaUrl(rel);
    return url == null ? null : cachedNetworkImage(url, cacheWidth: 160);
  }
}
