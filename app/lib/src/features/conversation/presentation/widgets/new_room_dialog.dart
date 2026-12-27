import 'package:flutter/material.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/tokens/theme_roles.dart';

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

class NewRoomDialog extends StatefulWidget {
  const NewRoomDialog({super.key});
  @override
  State<NewRoomDialog> createState() => _NewRoomDialogState();
}

class _NewRoomDialogState extends State<NewRoomDialog> {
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
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      title: Text(context.l10n.newRoom),
      content: SizedBox(
        width: 380,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: name,
                autofocus: true,
                onSubmitted: (_) => _create(),
                decoration: InputDecoration(labelText: context.l10n.roomName),
              ),
              SizedBox(height: context.space(8)),
              TextField(
                controller: purpose,
                minLines: 1,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: context.l10n.whatIsItForOptional,
                  hintText: context.l10n.eGLaunchTheSpringSale,
                ),
              ),
              SizedBox(height: context.space(12)),
              Wrap(
                spacing: context.space(4),
                runSpacing: context.space(4),
                children: [
                  for (final e in roomIcons.entries)
                    IconButton(
                      tooltip: e.key,
                      isSelected: icon == e.key,
                      style: IconButton.styleFrom(
                        backgroundColor: icon == e.key ? ThemeRoles.selectedFill(context) : null,
                      ),
                      onPressed: () => setState(() => icon = icon == e.key ? '' : e.key),
                      icon: Icon(e.value, size: context.iconSize(20)),
                    ),
                ],
              ),
              SizedBox(height: context.space(8)),
              Wrap(
                spacing: context.space(8),
                runSpacing: context.space(8),
                children: [
                  for (final c in roomColors)
                    InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => setState(() => color = color == c ? '' : c),
                      child: Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          color: roomColor(c),
                          shape: BoxShape.circle,
                          border: Border.all(color: color == c ? scheme.onSurface : Colors.transparent, width: 2),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(context.l10n.cancel)),
        FilledButton(onPressed: _create, child: Text(context.l10n.create)),
      ],
    );
  }
}
