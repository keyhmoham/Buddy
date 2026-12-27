import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../customization/app_style.dart';
import '../customization/props/props.dart';
import '../theme/theme_chrome.dart';
import '../tokens/avatar_colors.dart';
import 'page_metrics.dart';

/// What stands for a person, a chat or a space without a picture: its letter,
/// or [icon], on its own colours.
class LetterTile extends StatelessWidget {
  const LetterTile(
    this.name, {
    super.key,
    this.size,
    this.letters = 1,
    this.icon,
  });
  final String name;

  /// As large as the pictures of rows when null.
  final double? size;

  /// Two for the initials of an agent. A small tile only has room for one.
  final int letters;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final size = this.size ?? context.metrics.avatar;
    final fill = context.style(SurfaceProps.avatarFill);
    final own = fill != AvatarFill.accent;
    final ink = own ? Colors.white : p.onAvatar;
    final text = size < 28 ? _letter(name) : _initials();
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: ShapeDecoration(
        color: switch (fill) {
          AvatarFill.accent => p.avatar,
          AvatarFill.flat => AvatarColors.of(name).$1,
          AvatarFill.gradient => null,
        },
        gradient: fill == AvatarFill.gradient
            ? AvatarColors.gradient(name)
            : null,
        shape: context.style.shapeOf(context.avatarBorderRadius(size)),
      ),
      child: icon != null
          ? Icon(icon, size: (size * .48).roundToDouble(), color: ink)
          : Text(
              text,
              maxLines: 1,
              style: TextStyle(
                fontSize: text.length > 1
                    ? (size * .36).roundToDouble()
                    : size >= 36
                    ? context.text.lead * math.max(1, size / 60)
                    : size * .42,
                height: 1,
                fontWeight: context.weight(700),
                color: ink,
              ),
            ),
    );
  }

  String _initials() {
    final words = name.trim().split(RegExp(r'\s+'));
    if (letters < 2 || words.first.isEmpty) return _letter(name);
    return words.length > 1
        ? _letter(words.first) + _letter(words[1])
        : words.first.characters.take(2).toString().toUpperCase();
  }

  /// The first letter, not the sign before it.
  static String _letter(String name) {
    final text = name.trim().replaceFirst(RegExp('^[@#](?=.)'), '');
    return text.isEmpty ? '?' : text.characters.first.toUpperCase();
  }
}
