import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../data/models/messenger.dart';
import '../../rooms/domain/room_work.dart';

/// A bot's commands as the entries of the composer's "/" list.
List<PromptCommand> botPromptCommands(BotInfo? bot) => [
      for (final c in bot?.commands ?? const <BotCommand>[])
        if (c.command.isNotEmpty) PromptCommand('/${c.command}', '', c.description.isEmpty ? '/${c.command}' : c.description),
    ];

IconData _iconOf(BridgedButton b) => switch (b.kind) {
      'url' => Icons.open_in_new_rounded,
      'webapp' => Icons.apps_rounded,
      'copy' => Icons.copy_rounded,
      'switch_inline' => Icons.search_rounded,
      'profile' => Icons.person_outline_rounded,
      'buy' => Icons.payment_rounded,
      'request_phone' => Icons.phone_outlined,
      'request_geo' => Icons.place_outlined,
      'request_poll' => Icons.poll_outlined,
      _ => Icons.circle_outlined,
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
      padding: const EdgeInsets.only(top: 6),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        for (final row in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (var i = 0; i < row.length; i++) ...[
                  if (i > 0) const SizedBox(width: 4),
                  Expanded(child: _ButtonTile(button: row[i], busy: busy == row[i].id, onPress: onPress, fallback: scheme.primary)),
                ],
              ]),
            ),
          ),
      ]),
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
      borderRadius: BorderRadius.circular(10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('btn-${button.id}'),
        onTap: enabled ? () => onPress(button) : (button.actionable ? null : () => onPress(button)),
        child: Opacity(
          opacity: button.actionable ? 1 : .5,
          child: Container(
            constraints: const BoxConstraints(minHeight: 34),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            alignment: Alignment.center,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (busy)
                SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: color))
              else if (_iconed(button))
                Icon(_iconOf(button), size: 14, color: color),
              if (busy || _iconed(button)) const SizedBox(width: 5),
              Flexible(child: Text(button.text, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 13))),
            ]),
          ),
        ),
      ),
    );
  }
}

/// A bot's keyboard under the composer: its keys in rows, with a small bar to fold it away.
class BotKeyboardBar extends StatelessWidget {
  const BotKeyboardBar({super.key, required this.keyboard, required this.onKey, required this.folded, required this.onFold});
  final BridgedKeyboard keyboard;
  final void Function(BridgedButton key) onKey;
  final bool folded;
  final VoidCallback onFold;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fold = Align(
      alignment: AlignmentDirectional.centerEnd,
      child: InkWell(
        key: const ValueKey('bot-keyboard-fold'),
        borderRadius: BorderRadius.circular(12),
        onTap: onFold,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(folded ? Icons.keyboard_alt_outlined : Icons.keyboard_hide_outlined, size: 16, color: scheme.onSurfaceVariant),
            const SizedBox(width: 4),
            Text(folded ? context.l10n.botKeyboardShow : context.l10n.botKeyboardHide, style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant)),
          ]),
        ),
      ),
    );
    if (folded) return fold;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      fold,
      ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 188),
        child: SingleChildScrollView(
          key: const ValueKey('bot-keyboard'),
          padding: const EdgeInsets.fromLTRB(2, 2, 2, 6),
          child: MessageButtons(rows: keyboard.rows, onPress: onKey),
        ),
      ),
    ]);
  }
}
