import 'package:flutter/material.dart';

import '../../../core/l10n/inline_text.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/utils/billing_units.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_sheet.dart';
import '../../../design/widgets/page_metrics.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/row_parts.dart';
import '../../../domain/models/bot.dart';
import '../../../shared/widgets/bot_avatar.dart';

/// Something published: a tap tells all about it, Get adds it to a space.
class ListingRow extends StatelessWidget {
  const ListingRow({super.key, required this.listing, required this.onGet});

  final MarketListing listing;
  final VoidCallback onGet;

  String _kind(BuildContext context) => context.l10n.data(listing.kindLabel);

  String _installs(BuildContext context) => inlineText(
    context,
    '${shortCount(context, listing.installs)} ${listing.installs == 1 ? 'install' : 'installs'}',
    '${shortCount(context, listing.installs)} نصب',
  );

  /// Its kind, what it costs if it does, and how many have it (what it is
  /// about, while nobody has).
  String _line(BuildContext context) => [
    _kind(context),
    if (listing.price > 0) _priceLabel(context, listing),
    if (listing.installs > 0)
      _installs(context)
    else if (listing.description.isNotEmpty)
      isolated(listing.description)
    else if (listing.category.isNotEmpty)
      context.l10n.dataLoose(listing.category),
  ].join(' · ');

  void _showAll(BuildContext context) => showAppSheet<void>(
    context,
    Builder(
      builder: (sheet) => Padding(
        padding: EdgeInsets.fromLTRB(
          context.metrics.gutter,
          context.space(4),
          context.metrics.gutter,
          context.space(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                _ListingArt(listing: listing, radius: 32),
                SizedBox(width: context.space(8)),
                Expanded(
                  child: SheetTitle(
                    listing.name,
                    text: [
                      _kind(context),
                      if (listing.category.isNotEmpty)
                        context.l10n.dataLoose(listing.category),
                      _priceLabel(context, listing),
                      if (listing.installs > 0) _installs(context),
                    ].join(' · '),
                  ),
                ),
              ],
            ),
            if (listing.description.isNotEmpty)
              Padding(
                padding: context.insets(const EdgeInsets.fromLTRB(4, 12, 4, 4)),
                child: AutoDirection(
                  text: listing.description,
                  child: Text(listing.description),
                ),
              ),
            SizedBox(height: context.space(16)),
            WideButton(
              label: context.l10n.addToASpace,
              icon: AppIcons.plus,
              onPressed: () {
                Navigator.of(sheet).pop();
                onGet();
              },
            ),
          ],
        ),
      ),
    ),
    fullScreen: false,
  );

  @override
  Widget build(BuildContext context) => AppRow(
    leading: _ListingArt(listing: listing, radius: context.metrics.avatar / 2),
    title: listing.name,
    titleDirection: scriptDirectionOf(listing.name),
    subtitle: Text(
      _line(context),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: AppRow.subtitleStyle(context),
    ),
    end: RowButton(
      label: inlineText(context, 'Get', 'دریافت'),
      onPressed: onGet,
    ),
    onTap: () => _showAll(context),
  );
}

class _ListingArt extends StatelessWidget {
  const _ListingArt({required this.listing, required this.radius});

  final MarketListing listing;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return BotAvatar(
      bot:
          listing.bot ??
          Bot(
            id: listing.botId,
            ownerId: listing.publisherId,
            accountId: '',
            name: listing.name,
            kind: listing.isApp ? 'tool' : 'agent',
            vmType: '',
            status: '',
            avatar: listing.avatar,
          ),
      size: radius * 2);
  }
}

String _priceLabel(BuildContext context, MarketListing listing) =>
    listing.price == 0
    ? context.l10n.free
    : localDigits(context, formatLedgerCredits(listing.price));
