import 'package:flutter/material.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../design/customization/app_style.dart';
import '../../../../design/theme/shapes.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/widgets/app_menu.dart';
import '../../../../design/widgets/app_sheet.dart';
import '../../../../design/widgets/app_text_field.dart';
import '../../../../design/widgets/row_parts.dart';
import '../../../../design/widgets/sheet_body.dart';
import '../../../../design/widgets/soft_search_field.dart';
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
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Builder(
          builder: (anchor) => IntrinsicWidth(
            child: InkWell(
              key: const ValueKey('phone-country'),
              customBorder: context.style.shapeOf(context.corners(12)),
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
              child: InputDecorator(
                decoration: InputDecoration(fillColor: AppTextField.fillOf(context)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(country.flag, style: TextStyle(fontSize: context.text.body)),
                    SizedBox(width: context.space(6)),
                    Text(country.dialLabel, style: TextStyle(fontSize: context.text.body, height: 1.45)),
                    Icon(AppIcons.chevronDown, size: context.iconSize(18), color: context.palette.muted),
                  ],
                ),
              ),
            ),
          ),
        ),
        SizedBox(width: context.space(8)),
        Expanded(
          child: AppTextField(
            controller: controller,
            hint: placeholder,
            code: true,
            keyboard: TextInputType.phone,
            validator: validator,
          ),
        ),
      ],
    );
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
      height: AppSheetScope.inBottomSheetOf(context) ? MediaQuery.sizeOf(context).height * .7 : 420,
      child: SheetBody(
        top: Padding(
          padding: context.insets(const EdgeInsets.fromLTRB(12, 8, 12, 0)),
          child: SoftSearchField(hintText: appL10n.data('Search'), onChanged: (v) => setState(() => _q = v)),
        ),
        body: ListView.builder(
          itemCount: shown.length,
          itemBuilder: (_, i) {
            final c = shown[i];
            return AppRow(
              key: ValueKey('country-${c.iso}'),
              title: c.name,
              leading: Text(c.flag, style: TextStyle(fontSize: context.text.title)),
              minHeight: 52,
              end: Text(
                c.dialLabel,
                style: AppRow.subtitleStyle(
                  context,
                ).copyWith(color: c == widget.selected ? context.palette.accentText : null),
              ),
              onTap: () => Navigator.of(context).pop(c),
            );
          },
        ),
      ),
    );
  }
}
