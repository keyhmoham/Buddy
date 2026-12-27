import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/utils/context_extensions.dart';
import '../../../../core/utils/json_read.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/widgets/app_dialog.dart';
import '../../../computer/presentation/computer_monitor.dart';
import '../../../computer/presentation/computer_view.dart';
import '../../../computer/presentation/space_computer.dart';
import '../../../../data/providers.dart';

// The space's own facilities, shown as tabs of the workspace's left panel:
// its computer, the agent team's memory and the published previews. Files,
// apps, routines and usage live elsewhere (the file tree and file windows,
// the Apps tab, each room's routines and the space settings).

/// The space's computer: its screen, live, and its power. It follows the
/// node as the computer changes (whoever changed it), so it never needs
/// refreshing; its buttons wake or sleep it, replace it and open it.
class SpaceComputerTab extends ConsumerStatefulWidget {
  const SpaceComputerTab({
    super.key,
    required this.spaceId,
  });
  final String spaceId;
  @override
  ConsumerState<SpaceComputerTab> createState() => _SpaceComputerTabState();
}

class _SpaceComputerTabState extends ConsumerState<SpaceComputerTab> {
  late SpaceComputer _computer = _of(widget);

  SpaceComputer _of(SpaceComputerTab w) =>
      SpaceComputer.of(ref.read(buddyServiceProvider), w.spaceId);

  @override
  void initState() {
    super.initState();
    _computer.addListener(_changed);
  }

  @override
  void didUpdateWidget(SpaceComputerTab old) {
    super.didUpdateWidget(old);
    final next = _of(widget);
    if (identical(next, _computer)) return;
    _computer.removeListener(_changed);
    _computer = next..addListener(_changed);
  }

  @override
  void dispose() {
    _computer.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  Future<void> _do(Future<void> Function() action, String failed) async {
    try {
      await action();
    } catch (e) {
      if (mounted) context.showMessage('$failed: $e');
    }
  }

  Future<void> _replace() async {
    final ok = await showAppDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        icon: const Icon(AppIcons.rotateCcw),
        title: Text(context.l10n.replaceTheComputer),
        content: Text(
          context.l10n.itIsRebuiltFromTheLatest,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(context.l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(context.l10n.replace),
          ),
        ],
      ),
    );
    if (ok == true) await _do(_computer.replace, appL10n.data('Replace failed'));
  }

  void _open() =>
      openComputer(context, ref.read(buddyServiceProvider), widget.spaceId);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final info = _computer.info;
    final state = info.state;
    final loaded = _computer.loaded;
    final busy = !loaded || state.changing;
    final awake = state == ComputerState.awake;
    final specs = [
      if (info.cpu != null) '${_trim(info.cpu!)} vCPU',
      if (info.memoryMb != null) '${_gigabytes(info.memoryMb)} memory',
      if (info.diskMb != null) '${_gigabytes(info.diskMb)} disk',
    ].join(' · ');
    return ListView(
      padding: context.insets(const EdgeInsets.only(top: 4, bottom: 8)),
      children: [
        ComputerMonitor(computer: _computer, onOpen: _open),
        SizedBox(height: context.space(14)),
        Row(
          children: [
            ComputerStateLight(state),
            SizedBox(width: context.space(8)),
            Expanded(
              child: Text(
                loaded ? state.label : context.l10n.connecting,
                style: TextStyle(
                  fontSize: context.text.label,
                  fontWeight: context.weight(700),
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: context.space(3)),
        Text(
          !loaded
              ? context.l10n.readingTheComputer
              : awake && info.idleTimeout > Duration.zero
              ? context.l10n.sleepsAfterWithNothingUsingIt(_minutes(info.idleTimeout))
              : state == ComputerState.none
              ? context.l10n.wakeItToStartTheProject
              : state.off
              ? context.l10n.itsFilesAreKeptWhileIt
              : context.l10n.thisTakesAFewSeconds,
          style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant),
        ),
        if (_computer.error != null && loaded) ...[
          SizedBox(height: context.space(6)),
          Row(
            children: [
              Icon(AppIcons.cloudOff, size: context.iconSize(13), color: scheme.error),
              SizedBox(width: context.space(5)),
              Expanded(
                child: Text(
                  context.l10n.reconnectingToTheNode,
                  style: TextStyle(fontSize: context.text.small, color: scheme.error),
                ),
              ),
            ],
          ),
        ],
        SizedBox(height: context.space(14)),
        FilledButton.icon(
          onPressed: _open,
          icon: Icon(AppIcons.maximize2, size: context.iconSize(17)),
          label: Text(context.l10n.open),
        ),
        SizedBox(height: context.space(8)),
        Row(
          children: [
            Expanded(
              child: FilledButton.tonalIcon(
                onPressed: busy
                    ? null
                    : () => awake
                          ? _do(_computer.sleep, appL10n.data('Sleep failed'))
                          : _do(_computer.wake, appL10n.data('Wake failed')),
                icon: Icon(
                  awake
                      ? AppIcons.moon
                      : AppIcons.power,
                  size: context.iconSize(17),
                ),
                label: Text(awake ? context.l10n.sleep : context.l10n.wakeUp),
              ),
            ),
            SizedBox(width: context.space(8)),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: busy || state == ComputerState.none
                    ? null
                    : _replace,
                icon: Icon(AppIcons.rotateCcw, size: context.iconSize(17)),
                label: Text(context.l10n.replace),
              ),
            ),
          ],
        ),
        if (specs.isNotEmpty) ...[
          SizedBox(height: context.space(14)),
          Text(
            specs,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant),
          ),
        ],
      ],
    );
  }
}

String _trim(num v) => v == v.roundToDouble() ? '${v.round()}' : '$v';
String _minutes(Duration d) =>
    d.inMinutes >= 1 ? '${d.inMinutes} min' : '${d.inSeconds} s';

String _gigabytes(dynamic mb) =>
    mb == null ? '—' : '${(asJsonNum(mb) / 1024).toStringAsFixed(1)} GB';
