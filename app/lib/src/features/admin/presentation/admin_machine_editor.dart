import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/billing_units.dart';
import '../../../core/utils/json_read.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_colors.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/theme_surface.dart';
import '../../../design/widgets/app_amount_field.dart';
import '../../../design/widgets/app_inputs.dart';
import 'admin_cards.dart';
import 'admin_charts.dart';
import 'admin_model_editors.dart';
import 'admin_widgets.dart';
import '../../../design/theme/shapes.dart';

class MachineEditor extends StatefulWidget {
  const MachineEditor({
    super.key,
    required this.settings,
    required this.onSave,
  });
  final Map<String, dynamic> settings;
  final Future<dynamic> Function(Map<String, dynamic>) onSave;
  @override
  State<MachineEditor> createState() => _MachineEditorState();
}

class _MachineEditorState extends State<MachineEditor> {
  /// CPU in vCPUs, memory and disk in GB; null means automatic.
  late Map<String, double?> values = _initial();
  bool busy = false;

  Map<String, double?> _initial() {
    final m = asJsonMap(widget.settings['machine']);
    double? gb(dynamic v) => v == null ? null : asJsonNum(v) / 1024;
    double? n(dynamic v) => v == null || '$v'.isEmpty ? null : asJsonNum(v);
    return {
      'cpu': n(m['cpu']) ?? 2,
      'memory': gb(m['memory_mb']) ?? 2,
      'disk': gb(m['disk_mb']) ?? 4,
      'reserve_cpu': n(m['reserve_cpu']),
      'reserve_memory': gb(m['reserve_memory_mb']),
      'max_cpu': n(m['max_cpu']),
      'max_memory': gb(m['max_memory_mb']),
      'provider_idle_min': n(m['provider_idle_min']) ?? 30,
      'max_lifetime_min': n(m['max_lifetime_min']) ?? 480,
      'command_timeout_sec': n(m['command_timeout_sec']) ?? 300,
    };
  }

  bool get dirty {
    final initial = _initial();
    return values.entries.any((e) => initial[e.key] != e.value);
  }

  Future<void> save() async {
    setState(() => busy = true);
    try {
      int? mb(double? gb) => gb == null ? null : (gb * 1024).round();
      await widget.onSave({
        'cpu': values['cpu'],
        'memory_mb': mb(values['memory']),
        'disk_mb': mb(values['disk']),
        'reserve_cpu': values['reserve_cpu'],
        'reserve_memory_mb': mb(values['reserve_memory']),
        'max_cpu': values['max_cpu'],
        'max_memory_mb': mb(values['max_memory']),
        'provider_idle_min': values['provider_idle_min']?.round(),
        'max_lifetime_min': values['max_lifetime_min']?.round(),
        'command_timeout_sec': values['command_timeout_sec']?.round(),
      });
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  String _size(double v, String unit) => '${compactDecimal(v)} $unit';

  Widget sizeChips(
    String key,
    String label,
    List<double> options,
    String unit, {
    bool auto = false,
    String? hint,
  }) {
    final value = values[key];
    final all = <double>{...options, if (value != null) value}.toList()..sort();
    return AppChoiceField<double?>(
      label: label,
      hint: hint,
      value: value,
      onChanged: (v) => setState(() => values[key] = v),
      choices: [
        if (auto)
          AppChoice<double?>(
            null,
            context.l10n.automatic,
            icon: AppIcons.refreshCw,
          ),
        for (final o in all) AppChoice<double?>(o, _size(o, unit)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final cpu = values['cpu'] ?? 2;
    final memory = values['memory'] ?? 2;
    Widget range(
      String label,
      double? reserve,
      double billed,
      double? max,
      String unit,
    ) {
      final top = [
        billed,
        reserve ?? 0,
        max ?? billed * 2,
      ].reduce((a, b) => a > b ? a : b);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AdminText(label, style: TextStyle(fontWeight: context.weight(700))),
          AdminText(
            context.l10n.reserveBilledCeiling(reserve == null ? appL10n.data('auto') : _size(reserve, unit), _size(billed, unit), max == null ? appL10n.data('auto') : _size(max, unit)),
            style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant),
          ),
          SizedBox(height: context.space(8)),
          AdminStackedBar(
            legend: false,
            height: 14,
            slices: [
              AdminChartSlice(
                context.l10n.reserve,
                reserve ?? billed * .25,
                AppColors.successOf(context),
              ),
              AdminChartSlice(
                context.l10n.billed,
                billed - (reserve ?? billed * .25),
                scheme.primary,
              ),
              AdminChartSlice(
                context.l10n.burst,
                (max ?? billed * 2) - billed,
                AppColors.cyanOf(context),
              ),
              AdminChartSlice(
                '',
                top - (max ?? billed * 2) + .0001,
                context.surfaceColor(SurfaceRole.inset),
              ),
            ],
          ),
        ],
      );
    }

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 760),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SaveBar(
            dirty: dirty,
            busy: busy,
            onSave: save,
            onReset: () => setState(() => values = _initial()),
          ),
          AdminSectionCard(
            title: context.l10n.atAGlance,
            icon: AppIcons.chartNoAxesCombined,
            subtitle:
                context.l10n.fromTheIdleReserveThroughThe,
            child: Column(
              children: [
                range(
                  'CPU',
                  values['reserve_cpu'],
                  cpu,
                  values['max_cpu'],
                  'vCPU',
                ),
                SizedBox(height: context.space(16)),
                range(
                  'RAM',
                  values['reserve_memory'],
                  memory,
                  values['max_memory'],
                  'GB',
                ),
                SizedBox(height: context.space(14)),
                Wrap(
                  spacing: context.space(16),
                  runSpacing: context.space(6),
                  children: [
                    for (final (label, color) in [
                      ('Idle reserve', AppColors.successOf(context)),
                      ('Billed size', scheme.primary),
                      ('Burst', AppColors.cyanOf(context)),
                    ])
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: ShapeDecoration(
                              color: color,
                              shape: context.style.shapeOf(context.corners(3)),
                            ),
                          ),
                          SizedBox(width: context.space(6)),
                          AdminText(label, style: TextStyle(fontSize: context.text.small)),
                        ],
                      ),
                  ],
                ),
              ],
            ),
          ),
          SizedBox(height: context.space(16)),
          AdminSectionCard(
            title: context.l10n.billedSize,
            icon: AppIcons.cpu,
            subtitle: context.l10n.whatAProjectSComputerIs,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                sizeChips('cpu', 'vCPU', const [.5, 1, 2, 4, 8, 16], 'vCPU'),
                SizedBox(height: context.space(20)),
                sizeChips('memory', 'RAM', const [
                  .5,
                  1,
                  2,
                  4,
                  8,
                  16,
                  32,
                ], 'GB'),
                SizedBox(height: context.space(20)),
                AppAmountField(
                  label: context.l10n.disk,
                  value: values['disk'] ?? 4,
                  min: 1,
                  max: 200,
                  step: 1,
                  decimals: 0,
                  unit: 'GB',
                  presets: const [4, 10, 20, 50, 100],
                  presetLabel: (v) => '${compactDecimal(v)} GB',
                  format: (v) => '${compactDecimal(v)} GB',
                  onChanged: (v) => setState(() => values['disk'] = v),
                ),
              ],
            ),
          ),
          SizedBox(height: context.space(16)),
          AdminSectionCard(
            title: context.l10n.idleReserve,
            icon: AppIcons.moon,
            subtitle:
                context.l10n.theShareGuaranteedAndBilledWhile,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                sizeChips(
                  'reserve_cpu',
                  'vCPU',
                  const [.25, .5, 1, 2],
                  'vCPU',
                  auto: true,
                ),
                SizedBox(height: context.space(20)),
                sizeChips(
                  'reserve_memory',
                  'RAM',
                  const [.25, .5, 1, 2],
                  'GB',
                  auto: true,
                ),
              ],
            ),
          ),
          SizedBox(height: context.space(16)),
          AdminSectionCard(
            title: context.l10n.ceiling,
            icon: AppIcons.arrowUpToLine,
            subtitle: context.l10n.theMostABusyComputerCan,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                sizeChips(
                  'max_cpu',
                  'vCPU',
                  const [2, 4, 8, 16],
                  'vCPU',
                  auto: true,
                ),
                SizedBox(height: context.space(20)),
                sizeChips(
                  'max_memory',
                  'RAM',
                  const [4, 8, 16, 32],
                  'GB',
                  auto: true,
                ),
              ],
            ),
          ),
          SizedBox(height: context.space(16)),
          AdminSectionCard(
            title: context.l10n.timeLimits,
            icon: AppIcons.timer,
            subtitle:
                context.l10n.whenAnIdleComputerIsStopped,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppAmountField(
                  label: context.l10n.stopWhenIdleFor,
                  value: values['provider_idle_min'] ?? 30,
                  min: 5,
                  max: 1440,
                  step: 5,
                  decimals: 0,
                  unit: 'min',
                  presets: const [10, 30, 60, 120],
                  presetLabel: _minutes,
                  format: _minutes,
                  onChanged: (v) => setState(() {
                    values['provider_idle_min'] = v;
                    final life = values['max_lifetime_min'] ?? 480;
                    if (life < v) values['max_lifetime_min'] = v;
                  }),
                ),
                SizedBox(height: context.space(20)),
                AppAmountField(
                  label: context.l10n.longestRun,
                  value: values['max_lifetime_min'] ?? 480,
                  min: 30,
                  max: 1440,
                  step: 30,
                  decimals: 0,
                  unit: 'min',
                  presets: const [120, 480, 720, 1440],
                  presetLabel: _minutes,
                  format: _minutes,
                  onChanged: (v) => setState(() {
                    values['max_lifetime_min'] = v;
                    final idle = values['provider_idle_min'] ?? 30;
                    if (idle > v) values['provider_idle_min'] = v;
                  }),
                ),
                SizedBox(height: context.space(20)),
                AppAmountField(
                  label: context.l10n.oneCommandMayTake,
                  value: values['command_timeout_sec'] ?? 300,
                  min: 10,
                  max: 3600,
                  step: 10,
                  decimals: 0,
                  unit: 's',
                  presets: const [60, 300, 900, 3600],
                  presetLabel: _seconds,
                  format: _seconds,
                  onChanged: (v) =>
                      setState(() => values['command_timeout_sec'] = v),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _minutes(double v) => v >= 60 && v % 60 == 0
      ? '${(v / 60).round()} h'
      : v >= 60
      ? appL10n.hMin((v / 60).floor(), (v % 60).round())
      : '${v.round()} min';

  static String _seconds(double v) =>
      v >= 60 && v % 60 == 0 ? '${(v / 60).round()} min' : '${v.round()} s';
}
