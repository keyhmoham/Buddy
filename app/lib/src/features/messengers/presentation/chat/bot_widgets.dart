import 'package:flutter/material.dart';

import '../../../../design/theme/shapes.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../domain/models/messenger_message.dart';
import '../../../../domain/models/room_work.dart';

/// A bot's commands as the entries of the composer's "/" list.
List<PromptCommand> botPromptCommands(BotInfo? bot) => [
  for (final c in bot?.commands ?? const <BotCommand>[])
    if (c.command.isNotEmpty)
      PromptCommand('/${c.command}', '', c.description.isEmpty ? '/${c.command}' : c.description),
];

IconData _iconOf(BridgedButton b) => switch (b.kind) {
  'url' => AppIcons.externalLink,
  'webapp' => AppIcons.layoutGrid,
  'copy' => AppIcons.copy,
  'switch_inline' => AppIcons.search,
  'profile' => AppIcons.person,
  'buy' => AppIcons.creditCard,
  'request_phone' => AppIcons.phone,
  'request_geo' => AppIcons.mapPin,
  'request_poll' => AppIcons.chartBar,
  _ => AppIcons.circle,
};

/// Whether a button shows an icon beside its text (the ones that leave the chat, or ask for something).
bool _iconed(BridgedButton b) => b.kind != 'callback' && b.kind != 'text' && b.kind != 'disabled';

Color _tint(BuildContext context, BridgedButton b, Color fallback) {
  final s = Theme.of(context).colorScheme;
  return switch (b.style) {
    'danger' => s.error,
    'success' => const Color(0xFF2E9E5B),
    'primary' => s.primary,
    _ => fallback,
  };
}

/// The rows of buttons under a message (a bot's inline keyboard): each row's buttons share its width, like in the network's own app.
class MessageButtons extends StatelessWidget {
  const MessageButtons({super.key, required this.rows, required this.onPress, this.busy = ''});
  final List<List<BridgedButton>> rows;
  final void Function(BridgedButton button) onPress;

  /// The id of the button whose answer is awaited (drawn with a spinner).
  final String busy;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: context.insets(const EdgeInsets.only(top: 6)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final row in rows)
            Padding(
              padding: context.insets(const EdgeInsets.only(bottom: 4)),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < row.length; i++) ...[
                      if (i > 0) SizedBox(width: context.space(4)),
                      Expanded(
                        child: _ButtonTile(
                          button: row[i],
                          busy: busy == row[i].id,
                          onPress: onPress,
                          fallback: scheme.primary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ButtonTile extends StatelessWidget {
  const _ButtonTile({required this.button, required this.busy, required this.onPress, required this.fallback});
  final BridgedButton button;
  final bool busy;
  final void Function(BridgedButton button) onPress;
  final Color fallback;

  @override
  Widget build(BuildContext context) {
    final color = _tint(context, button, fallback);
    final enabled = button.actionable && !busy;
    return Material(
      color: color.withValues(alpha: .14),
      shape: context.style.shapeOf(context.corners(12)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('btn-${button.id}'),
        onTap: enabled ? () => onPress(button) : (button.actionable ? null : () => onPress(button)),
        child: Opacity(
          opacity: button.actionable ? 1 : .5,
          child: Container(
            constraints: const BoxConstraints(minHeight: 34),
            padding: context.insets(const EdgeInsets.symmetric(horizontal: 8, vertical: 6)),
            alignment: Alignment.center,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (busy)
                  SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: color))
                else if (_iconed(button))
                  Icon(_iconOf(button), size: context.iconSize(14), color: color),
                if (busy || _iconed(button)) SizedBox(width: context.space(5)),
                Flexible(
                  child: Text(
                    button.text,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: color, fontWeight: context.weight(700), fontSize: context.text.label),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A bot's keyboard: its keys in rows. The composer shows it below the text field (see RoomChat.keyboardPanel).
class BotKeyboardPanel extends StatelessWidget {
  const BotKeyboardPanel({super.key, required this.keyboard, required this.onKey});
  final BridgedKeyboard keyboard;
  final void Function(BridgedButton key) onKey;

  @override
  Widget build(BuildContext context) => MessageButtons(rows: keyboard.rows, onPress: onKey);
}
