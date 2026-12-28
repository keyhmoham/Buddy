import 'package:flutter/material.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../design/customization/app_style.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/widgets/accent_choices.dart';
import '../../../../design/widgets/app_form.dart';
import '../../../../design/widgets/app_inputs.dart';
import '../../../../design/widgets/app_text_field.dart';

/// A room to create: its name and, optionally, what it is for with an icon
/// and a colour. A room made for something is greeted by the lead, who
/// offers three things to start on; its agents are told what it is for.
typedef NewRoom = ({String name, String purpose, String icon, String color});

/// The icons a room can wear, by the names the node stores.
const roomIcons = <String, IconData>{
  'chat': AppIcons.chat,
  'rocket': AppIcons.rocket,
  'shopping_cart': AppIcons.shoppingCart,
  'campaign': AppIcons.megaphone,
  'code': AppIcons.code,
  'design': AppIcons.palette,
  'finance': AppIcons.landmark,
  'support': AppIcons.headset,
  'research': AppIcons.flaskConical,
  'calendar': AppIcons.calendar,
};

/// The colours a room can wear.
const roomColors = <String>['#3b82f6', '#10b981', '#f59e0b', '#ef4444', '#8b5cf6', '#ec4899', '#14b8a6', '#64748b'];

Color roomColor(String hex) => Color(int.parse('ff${hex.substring(1)}', radix: 16));

/// Asks for a room to create; null when it was called off.
Future<NewRoom?> askNewRoom(BuildContext context) => showAppForm<NewRoom>(context, const _NewRoomForm(), maxWidth: 460);

class _NewRoomForm extends StatefulWidget {
  const _NewRoomForm();
  @override
  State<_NewRoomForm> createState() => _NewRoomFormState();
}

class _NewRoomFormState extends State<_NewRoomForm> {
  final name = TextEditingController();
  final purpose = TextEditingController();
  String icon = '';
  String color = '';

  @override
  void dispose() {
    name.dispose();
    purpose.dispose();
    super.dispose();
  }

  void _create() {
    final n = name.text.trim();
    if (n.isEmpty) return;
    Navigator.pop<NewRoom>(context, (name: n, purpose: purpose.text.trim(), icon: icon, color: color));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: name,
    builder: (context, _) => AppFormFrame(
      title: context.l10n.newRoom,
      submit: context.l10n.create,
      onSubmit: name.text.trim().isEmpty ? null : _create,
      children: [
        AppTextField(
          controller: name,
          label: context.l10n.roomName,
          autofocus: true,
          action: TextInputAction.next,
          capitals: TextCapitalization.sentences,
        ),
        AppTextField(
          controller: purpose,
          label: context.l10n.whatIsItForOptional,
          hint: context.l10n.eGLaunchTheSpringSale,
          maxLines: 3,
          capitals: TextCapitalization.sentences,
        ),
        _Choices(
          label: context.l10n.iconOptional,
          children: [
            for (final e in roomIcons.entries)
              _RoomIcon(
                icon: e.value,
                selected: icon == e.key,
                onTap: () => setState(() => icon = icon == e.key ? '' : e.key),
              ),
          ],
        ),
        _Choices(
          label: context.l10n.colorOptional,
          children: [
            for (final c in roomColors)
              AccentChoice(
                color: roomColor(c),
                selected: color == c,
                label: context.l10n.color,
                onTap: () => setState(() => color = color == c ? '' : c),
              ),
          ],
        ),
      ],
    ),
  );
}

class _Choices extends StatelessWidget {
  const _Choices({required this.label, required this.children});
  final String label;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      AppFieldLabel(label),
      Wrap(spacing: context.space(8), runSpacing: context.space(8), children: children),
    ],
  );
}

class _RoomIcon extends StatelessWidget {
  const _RoomIcon({required this.icon, required this.selected, required this.onTap});
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? p.soft : p.field,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox.square(
            dimension: 44,
            child: Icon(icon, size: context.iconSize(20), color: selected ? p.onSoft : p.secondary),
          ),
        ),
      ),
    );
  }
}
