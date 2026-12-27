import 'package:flutter/material.dart';
import '../../../core/l10n/l10n.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_form.dart';
import '../../../design/widgets/app_inputs.dart';
import '../../../design/widgets/app_pairs_editor.dart';

class McpForm extends StatefulWidget {
  const McpForm({super.key, required this.initial, required this.editing});
  final Map<String, dynamic> initial;
  final bool editing;
  @override
  State<McpForm> createState() => _McpFormState();
}

class _McpFormState extends State<McpForm> {
  final formKey = GlobalKey<FormState>();
  late final name =
      TextEditingController(text: '${widget.initial['name'] ?? ''}');
  late final url =
      TextEditingController(text: '${widget.initial['url'] ?? ''}');
  final token = TextEditingController();
  late String auth = '${widget.initial['auth'] ?? ''}' == 'user' ? 'user' : '';
  Map<String, String> headers = const {};
  bool listed = true;
  bool obscure = true;

  @override
  void dispose() {
    name.dispose();
    url.dispose();
    token.dispose();
    super.dispose();
  }

  void submit() {
    if (!(formKey.currentState?.validate() ?? false)) return;
    final shared = auth.isEmpty;
    Navigator.pop(context, {
      if (widget.editing)
        'bot': widget.initial['bot']
      else
        'name': name.text.trim(),
      'url': url.text.trim(),
      'auth': auth,
      if (shared && token.text.trim().isNotEmpty) 'token': token.text.trim(),
      if (shared && headers.isNotEmpty) 'headers': headers,
      if (!widget.editing) 'listed': listed,
    });
  }

  @override
  Widget build(BuildContext context) {
    return AppFormFrame(
      formKey: formKey,
      icon: AppIcons.hub,
      title: widget.editing
          ? context.l10n.edit5(name.text.isEmpty ? 'app' : name.text)
          : context.l10n.addAnApp,
      subtitle:
          context.l10n.anAppServedByAnMcp,
      submit: widget.editing ? context.l10n.save : context.l10n.addApp,
      onSubmit: submit,
      children: [
        if (!widget.editing)
          TextFormField(
            controller: name,
            decoration: InputDecoration(
                labelText: context.l10n.name,
                hintText: context.l10n.marketData,
                prefixIcon: const Icon(AppIcons.tag)),
            validator: (v) =>
                (v ?? '').trim().isEmpty ? context.l10n.giveItAName : null,
          ),
        TextFormField(
          controller: url,
          keyboardType: TextInputType.url,
          decoration: InputDecoration(
              labelText: context.l10n.serverUrl,
              hintText: 'https://mcp.example.com/sse',
              prefixIcon: const Icon(AppIcons.link)),
          validator: (v) {
            final uri = Uri.tryParse((v ?? '').trim());
            return uri == null ||
                    !(uri.scheme == 'https' || uri.scheme == 'http') ||
                    uri.host.isEmpty
                ? context.l10n.enterTheFullHttpSAddress
                : null;
          },
        ),
        AppSegmentedField<String>(
          label: 'Sign-in',
          value: auth,
          onChanged: (v) => setState(() => auth = v),
          choices: [
            AppChoice('', context.l10n.sharedKey,
                icon: AppIcons.keyRound,
                hint: context.l10n.everyoneUsesTheCredentialsYouEnter),
            AppChoice('user', context.l10n.eachPerson,
                icon: AppIcons.contactRound,
                hint:
                    context.l10n.peopleConnectTheirOwnAccountThe),
          ],
        ),
        if (auth.isEmpty) ...[
          TextField(
            controller: token,
            obscureText: obscure,
            decoration: InputDecoration(
                labelText: widget.editing ? context.l10n.newAccessToken : context.l10n.accessToken,
                helperText: widget.editing
                    ? context.l10n.leaveEmptyToKeepTheCurrent
                    : context.l10n.sentAsABearerTokenOptional,
                prefixIcon: const Icon(AppIcons.keyRound),
                suffixIcon: IconButton(
                    onPressed: () => setState(() => obscure = !obscure),
                    icon: Icon(obscure
                        ? AppIcons.eye
                        : AppIcons.eyeOff))),
          ),
          AppPairsEditor(
            label: context.l10n.extraHeaders,
            hint: context.l10n.forServersThatExpectTheirOwn,
            keyHint: context.l10n.header,
            valueHint: context.l10n.value,
            obscureValues: true,
            initial: const {},
            onChanged: (v) => headers = v,
          ),
        ],
        if (!widget.editing)
          AppSwitchCard(
            icon: AppIcons.globe,
            title: context.l10n.listInTheCatalog,
            subtitle: context.l10n.everyProjectOnThisNodeCan,
            value: listed,
            onChanged: (v) => setState(() => listed = v),
          ),
      ],
    );
  }
}
