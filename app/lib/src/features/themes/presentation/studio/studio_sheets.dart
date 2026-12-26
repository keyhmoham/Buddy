import 'package:flutter/material.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../design/customization/app_style.dart';
import '../../../../design/customization/props/props.dart';
import '../../../../design/standards/guard.dart';
import '../../../../design/theme/pack_switch.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/widgets/app_form.dart';
import '../../../../design/widgets/app_inputs.dart';
import '../../../../design/widgets/app_sheet.dart';
import '../../../../design/widgets/page_parts.dart';
import '../../../../design/widgets/row_parts.dart';
import 'prop_editor.dart';
import 'theme_studio_model.dart';
import '../../../../design/theme/style_context.dart';

/// What the standards moved, what it became and why.
Future<void> showStandards(BuildContext context, ThemeStudioModel model) =>
    showAppSheet<void>(
      context,
      ListView(
        shrinkWrap: true,
        padding: context.insets(const EdgeInsets.fromLTRB(16, 0, 16, 24)),
        children: [
          SheetTitle(
            inLanguage('Design standards', 'استانداردهای طراحی'),
            text: model.findings.isEmpty
                ? inLanguage(
                    'Every value of this theme is within them: text can be '
                        'read, controls can be hit, and it holds in light and '
                        'dark.',
                    'همه‌ی مقدارهای این پوسته در چارچوب آن‌هاست: نوشته‌ها خوانا، '
                        'دکمه‌ها راحت و هر دو حالت روشن و تیره درست است.',
                  )
                : inLanguage(
                    'These were moved to the closest value that is allowed.',
                    'این‌ها به نزدیک‌ترین مقدار مجاز رفتند.',
                  ),
          ),
          if (model.findings.isNotEmpty)
            ListCard(
              inset: 0,
              children: [for (final f in model.findings) _FindingRow(f)],
            ),
        ],
      ),
      isScrollControlled: true,
      fullScreen: false,
    );

/// What the theme asked for, what it got, and why.
class _FindingRow extends StatelessWidget {
  const _FindingRow(this.finding);
  final Finding finding;

  @override
  Widget build(BuildContext context) {
    final prop = Props.byPath[finding.name];
    return AppRow(
      title: prop?.label ?? finding.name,
      titleLines: 2,
      subtitle: Text(
        finding.why,
        textDirection: TextDirection.ltr,
        style: AppRow.subtitleStyle(context),
      ),
      end: prop == null ? null : const Icon(AppIcons.info),
      onTap: prop == null ? null : () => showStandard(context, prop),
    );
  }
}

/// What to do with the finished theme.
enum StudioEnd { tryOn, save, publish }

/// Asks for the name and what to do with it; null when nothing.
Future<StudioEnd?> finishTheme(BuildContext context, ThemeStudioModel model) =>
    showAppForm<StudioEnd>(context, _Finish(model));

class _Finish extends StatefulWidget {
  const _Finish(this.model);
  final ThemeStudioModel model;

  @override
  State<_Finish> createState() => _FinishState();
}

class _FinishState extends State<_Finish> {
  late final _name = TextEditingController(text: widget.model.name);
  late final _about = TextEditingController(text: widget.model.description);
  bool _publish = false;

  @override
  void dispose() {
    _name.dispose();
    _about.dispose();
    super.dispose();
  }

  void _end(StudioEnd how) {
    widget.model
      ..name = _name.text
      ..description = _about.text;
    Navigator.pop(context, how);
  }

  @override
  Widget build(BuildContext context) => ListView(
    shrinkWrap: true,
    padding: context.insets(const EdgeInsets.fromLTRB(20, 8, 20, 24)),
    children: [
      SheetTitle(context.l10n.saveTheme),
      AppFieldLabel(context.l10n.name),
      TextField(key: const ValueKey('studio-name'), controller: _name),
      SizedBox(height: context.space(8)),
      AppFieldLabel(context.l10n.description),
      TextField(controller: _about, maxLines: 2),
      SizedBox(height: context.space(12)),
      ListCard(
        children: [
          AppRow(
            title: context.l10n.publishToStore,
            subtitle: Text(
              context.l10n.submitForMarketplaceReview,
              style: AppRow.subtitleStyle(context),
            ),
            end: PackSwitch(
              value: _publish,
              onChanged: (v) => setState(() => _publish = v),
            ),
            onTap: () => setState(() => _publish = !_publish),
          ),
          AppRow(
            title: inLanguage('Theme file', 'فایل پوسته'),
            subtitle: Text(
              inLanguage('Read, copy or paste it', 'خواندن، کپی یا چسباندن'),
              style: AppRow.subtitleStyle(context),
            ),
            end: const RowArrow(),
            onTap: () => showThemeFile(context, widget.model),
          ),
        ],
      ),
      SizedBox(height: context.space(16)),
      FilledButton(
        onPressed: () => _end(_publish ? StudioEnd.publish : StudioEnd.save),
        child: Text(context.l10n.saveTheme),
      ),
      SizedBox(height: context.space(8)),
      WideButton(
        quiet: true,
        label: inLanguage('Only try it on', 'فقط امتحان کن'),
        onPressed: () => _end(StudioEnd.tryOn),
      ),
    ],
  );
}

/// The whole theme as text. What is pasted counts once it is used.
Future<void> showThemeFile(BuildContext context, ThemeStudioModel model) =>
    showAppForm<void>(context, _ThemeFile(model));

class _ThemeFile extends StatefulWidget {
  const _ThemeFile(this.model);
  final ThemeStudioModel model;

  @override
  State<_ThemeFile> createState() => _ThemeFileState();
}

class _ThemeFileState extends State<_ThemeFile> {
  late final _file = TextEditingController(text: widget.model.json);

  @override
  void dispose() {
    _file.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.model,
    builder: (context, _) => ListView(
      shrinkWrap: true,
      padding: context.insets(const EdgeInsets.fromLTRB(20, 8, 20, 24)),
      children: [
        SheetTitle(inLanguage('Theme file', 'فایل پوسته')),
        TextField(
          controller: _file,
          maxLines: 14,
          textDirection: TextDirection.ltr,
          style: TextStyle(
            fontFamily: 'monospace',
            fontSize: context.text.small,
            height: 1.35,
          ),
        ),
        if (widget.model.error case final error?)
          Padding(
            padding: context.insets(const EdgeInsets.only(top: 8)),
            child: Text(error, style: TextStyle(color: context.palette.danger)),
          ),
        SizedBox(height: context.space(12)),
        FilledButton(
          onPressed: () {
            if (widget.model.loadJson(_file.text)) Navigator.pop(context);
          },
          child: Text(context.l10n.applyJsonToDraft),
        ),
      ],
    ),
  );
}
