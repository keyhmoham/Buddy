import 'package:flutter/material.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/tokens/app_text.dart';
import '../../../../design/widgets/overlay_panels.dart';
import 'phone_countries.dart';

/// A phone number box with a country menu beside it (flag, name, calling code). The person types the national
/// number; the code is added by [composePhone] when the form is sent, not here.
class PhoneNumberField extends StatelessWidget {
  const PhoneNumberField({
    super.key,
    required this.controller,
    required this.country,
    required this.onCountry,
    this.validator,
    this.placeholder,
  });

  final TextEditingController controller;
  final PhoneCountry country;
  final ValueChanged<PhoneCountry> onCountry;
  final FormFieldValidator<String>? validator;
  final String? placeholder;

  @override
  Widget build(BuildContext context) {
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Builder(
        builder: (anchor) => InkWell(
          key: const ValueKey('phone-country'),
          borderRadius: BorderRadius.circular(12),
          onTap: () async {
            final picked = await showAppPicker<PhoneCountry>(
              context: context,
              anchor: anchor,
              isScrollControlled: true,
              maxHeight: 460,
              builder: (_) => _CountryList(selected: country),
            );
            if (picked != null) onCountry(picked);
          },
          child: Container(
            height: 52,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(country.flag, style: const TextStyle(fontSize: AppText.heading)),
              const SizedBox(width: 6),
              Text(country.dialLabel, style: const TextStyle(fontSize: AppText.body)),
              const Icon(AppIcons.chevronDown),
            ]),
          ),
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: TextFormField(
          controller: controller,
          keyboardType: TextInputType.phone,
          autocorrect: false,
          enableSuggestions: false,
          decoration: InputDecoration(hintText: placeholder),
          validator: validator,
        ),
      ),
    ]);
  }
}

class _CountryList extends StatefulWidget {
  const _CountryList({required this.selected});
  final PhoneCountry selected;
  @override
  State<_CountryList> createState() => _CountryListState();
}

class _CountryListState extends State<_CountryList> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final q = _q.trim().toLowerCase().replaceFirst('+', '');
    final shown = [
      for (final c in phoneCountries)
        if (q.isEmpty || c.name.toLowerCase().contains(q) || c.iso.toLowerCase() == q || '${c.dial}'.startsWith(q)) c,
    ];
    return SizedBox(
      height: 420,
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: TextField(
            autofocus: false,
            decoration: InputDecoration(prefixIcon: Icon(AppIcons.search), hintText: appL10n.data('Search')),
            onChanged: (v) => setState(() => _q = v),
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: shown.length,
            itemBuilder: (_, i) {
              final c = shown[i];
              return ListTile(
                key: ValueKey('country-${c.iso}'),
                dense: true,
                leading: Text(c.flag, style: const TextStyle(fontSize: AppText.title)),
                title: Text(c.name),
                trailing: Text(c.dialLabel),
                selected: c == widget.selected,
                onTap: () => Navigator.of(context).pop(c),
              );
            },
          ),
        ),
      ]),
    );
  }
}
