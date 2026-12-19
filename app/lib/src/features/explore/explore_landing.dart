import 'package:flutter/material.dart';

import '../../shared/pet/decillion_look.dart';
import 'explore_text.dart';

/// The resting page's top: the assistant's own (configurable) creature,
/// a greeting and a one-line invitation. Tapping the creature opens the
/// assistant.
class ExploreCrest extends StatelessWidget {
  const ExploreCrest({super.key, required this.handle, required this.onTap});

  final String handle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fa = Localizations.localeOf(context).languageCode == 'fa';
    final hour = DateTime.now().hour;
    final greeting = hour < 12
        ? exploreText(context, 'Good morning', 'صبح بخیر')
        : hour < 18
        ? exploreText(context, 'Good afternoon', 'عصر بخیر')
        : exploreText(context, 'Good evening', 'شب بخیر');
    final name = handle.isEmpty
        ? ''
        : fa
        ? '، $handle'
        : ', ${handle[0].toUpperCase()}${handle.substring(1)}';
    return Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 22),
      child: Column(
        children: [
          GestureDetector(
            key: const ValueKey('explore-assistant'),
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: DecillionPet(
              size: 92,
              interactive: true,
              semanticLabel: exploreText(
                context,
                'Open the assistant',
                'باز کردن دستیار',
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            '$greeting$name',
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            exploreText(
              context,
              'Search Buddy, or ask anything',
              'در بادی جستجو کنید یا هر چیزی بپرسید',
            ),
            textAlign: TextAlign.center,
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13.5),
          ),
        ],
      ),
    );
  }
}

/// One suggestion under the field.
class ExploreSuggestion {
  const ExploreSuggestion(this.icon, this.en, this.fa, this.onTap);
  final IconData icon;
  final String en;
  final String fa;
  final VoidCallback onTap;
}

/// A few quiet shortcuts under the resting search field.
class ExploreSuggestions extends StatelessWidget {
  const ExploreSuggestions({super.key, required this.items});
  final List<ExploreSuggestion> items;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 18),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final s in items)
            ActionChip(
              avatar: Icon(s.icon, size: 16, color: scheme.primary),
              label: Text(exploreText(context, s.en, s.fa)),
              onPressed: s.onTap,
              labelStyle: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
              backgroundColor: scheme.surfaceContainerHigh,
              side: BorderSide(color: scheme.outlineVariant),
              shape: const StadiumBorder(),
              visualDensity: VisualDensity.compact,
            ),
        ],
      ),
    );
  }
}
