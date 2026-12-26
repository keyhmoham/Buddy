import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/l10n/inline_text.dart';
import '../theme/style_context.dart';
import '../tokens/app_icons.dart';
import '../tokens/app_shape.dart';
import 'glass_surface.dart';
import 'page_parts.dart';
import 'page_tiles.dart';
import 'row_parts.dart';
import 'sky_ui.dart' show SoftMetaChip;
import '../customization/app_style.dart';
import 'page_metrics.dart';

/// The picture at the top of a profile.
const profileAvatarSize = 96.0;

/// The top of a profile: a large picture, the name, and one line on who or
/// where they are.
class ProfileHero extends StatelessWidget {
  const ProfileHero({
    super.key,
    required this.avatar,
    required this.name,
    this.status = '',
    this.verified = false,
    this.bot = false,
    this.warning = '',
    this.online = false,
    this.nameKey = const ValueKey('profile-name'),
  });
  final Widget avatar;
  final String name;
  final String status;
  final bool verified;
  final bool bot;

  /// Shown in red under the status: the network calls the account a scam.
  final String warning;

  /// Someone is here now: the status takes the accent.
  final bool online;
  final Key nameKey;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      children: [
        avatar,
        SizedBox(height: context.space(12)),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Semantics(
                header: true,
                child: Text(
                  name,
                  key: nameKey,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(color: p.ink, height: 1.55),
                ),
              ),
            ),
            if (verified) ...[
              SizedBox(width: context.space(5)),
              VerifiedMark(
                key: const ValueKey('profile-verified'),
                label: inlineText(context, 'Verified', 'تأییدشده'),
              ),
            ],
            if (bot) ...[
              SizedBox(width: context.space(5)),
              Icon(
                AppIcons.bot,
                key: const ValueKey('profile-bot'),
                size: context.iconSize(20),
                color: p.secondary,
              ),
            ],
          ],
        ),
        if (status.isNotEmpty)
          Text(
            status,
            key: const ValueKey('profile-status'),
            textAlign: TextAlign.center,
            style: AppRow.subtitleStyle(
              context,
            ).copyWith(color: online ? p.accentText : null),
          ),
        if (warning.isNotEmpty)
          Padding(
            padding: context.insets(const EdgeInsets.only(top: 8)),
            child: SoftMetaChip(
              key: const ValueKey('profile-warning'),
              label: warning,
              accent: p.danger,
            ),
          ),
      ],
    );
  }
}

/// The row of tiles under a profile's name.
class ProfileActions extends StatelessWidget {
  const ProfileActions({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => children.isEmpty
      ? const SizedBox.shrink()
      : Padding(
          padding: context.insets(const EdgeInsets.only(top: 16)),
          child: Row(
            children: [
              for (final (i, c) in children.indexed) ...[
                if (i > 0) SizedBox(width: context.space(8)),
                Expanded(child: c),
              ],
            ],
          ),
        );
}

/// One of the [ProfileActions]: an icon over its name.
class ProfileAction extends StatelessWidget {
  const ProfileAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.destructive = false,
  });
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final ink = destructive ? p.danger : p.onSoft;
    return Semantics(
      button: true,
      child: Opacity(
        opacity: onTap == null ? .45 : 1,
        child: GlassSurface(
          borderRadius: context.corners(AppShape.inner),
          onTap: onTap,
          child: SizedBox(
            height: 72,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: context.iconSize(22), color: ink),
                SizedBox(height: context.space(4)),
                Padding(
                  padding: context.insets(const EdgeInsets.symmetric(horizontal: 6)),
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: context.text.label,
                      height: 1.55,
                      fontWeight: context.weight(600),
                      color: ink,
                    ),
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

/// A number of a profile, over what it counts; a tap may open what it counts.
typedef ProfileFact = ({String value, String label, VoidCallback? onTap});

/// A few numbers side by side.
class ProfileFacts extends StatelessWidget {
  const ProfileFacts(this.facts, {super.key});
  final List<ProfileFact> facts;

  @override
  Widget build(BuildContext context) => Padding(
    padding: context.insets(const EdgeInsets.only(top: 12)),
    child: ListCard(
      children: [
        Row(
          children: [
            for (final fact in facts)
              Expanded(
                child: InkWell(
                  onTap: fact.onTap,
                  child: Padding(
                    padding: context.insets(
                      const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
                    ),
                    child: Column(
                      children: [
                        Text(
                          localDigits(context, fact.value),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        Text(
                          fact.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppRow.subtitleStyle(context),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    ),
  );
}

/// A named card of a profile's rows.
class ProfileSection extends StatelessWidget {
  const ProfileSection({super.key, this.title = '', required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => children.isEmpty
      ? const SizedBox.shrink()
      : Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (title.isEmpty)
              SizedBox(height: context.space(12))
            else
              SectionTitle(title),
            ListCard(children: children),
          ],
        );
}

/// One fact of a profile over what it is; a tap copies it.
class ProfileRow extends StatelessWidget {
  const ProfileRow({
    super.key,
    required this.label,
    required this.value,
    this.icon = AppIcons.info,
    this.copy = true,
    this.onTap,
    this.maxLines = 6,
  });
  final String label;
  final String value;
  final IconData icon;
  final bool copy;
  final VoidCallback? onTap;
  final int maxLines;

  Future<void> _copy(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(inlineText(context, 'Copied', 'کپی شد')),
        duration: const Duration(seconds: 1),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AppRow(
    leading: IconTile(icon),
    title: value,
    titleLines: maxLines,
    subtitle: Text(label, style: AppRow.subtitleStyle(context)),
    end: onTap == null ? null : const RowArrow(),
    onTap: onTap ?? (copy ? () => _copy(context) : null),
  );
}
