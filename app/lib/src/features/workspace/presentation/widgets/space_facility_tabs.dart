import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../shared/app_dependencies.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/tokens/app_text.dart';
import '../../../../core/utils/context_extensions.dart';
import '../../../computer/presentation/computer_view.dart';
import '../../../computer/presentation/space_computer.dart';
import '../../../../design/widgets/app_dialog.dart';
import '../../../computer/presentation/computer_monitor.dart';
import '../../../../core/utils/json_read.dart';

// The space's own facilities, shown as tabs of the workspace's left panel:
// its computer, the agent team's memory and the published previews. Files,
// apps, routines and usage live elsewhere (the file tree and file windows,
// the Apps tab, each room's routines and the space settings).

/// The space's computer: its screen, live, and its power. It follows the
/// node as the computer changes (whoever changed it), so it never needs
/// refreshing; its buttons wake or sleep it, replace it and open it.
class SpaceComputerTab extends StatefulWidget {
  const SpaceComputerTab({
    super.key,
    required this.dependencies,
    required this.spaceId,
  });
  final AppDependencies dependencies;
  final String spaceId;
  @override
  State<SpaceComputerTab> createState() => _SpaceComputerTabState();
}

class _SpaceComputerTabState extends State<SpaceComputerTab> {
  late SpaceComputer _computer = _of(widget);

  static SpaceComputer _of(SpaceComputerTab w) =>
      SpaceComputer.of(w.dependencies.service, w.spaceId);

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
      openComputer(context, widget.dependencies.service, widget.spaceId);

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
      padding: const EdgeInsets.only(top: 4, bottom: 8),
      children: [
        ComputerMonitor(computer: _computer, onOpen: _open),
        const SizedBox(height: 14),
        Row(
          children: [
            ComputerStateLight(state),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                loaded ? state.label : context.l10n.connecting,
                style: const TextStyle(
                  fontSize: AppText.label,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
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
          style: TextStyle(fontSize: AppText.small, color: scheme.onSurfaceVariant),
        ),
        if (_computer.error != null && loaded) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              Icon(AppIcons.cloudOff, size: 13, color: scheme.error),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  context.l10n.reconnectingToTheNode,
                  style: TextStyle(fontSize: AppText.small, color: scheme.error),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: _open,
          icon: const Icon(AppIcons.maximize2, size: 17),
          label: Text(context.l10n.open),
        ),
        const SizedBox(height: 8),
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
                  size: 17,
                ),
                label: Text(awake ? context.l10n.sleep : context.l10n.wakeUp),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: busy || state == ComputerState.none
                    ? null
                    : _replace,
                icon: const Icon(AppIcons.rotateCcw, size: 17),
                label: Text(context.l10n.replace),
              ),
            ),
          ],
        ),
        if (specs.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text(
            specs,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: AppText.small, color: scheme.onSurfaceVariant),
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
