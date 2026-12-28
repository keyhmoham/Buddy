import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/error_text.dart';
import 'settings_kit.dart';

/// Rows of the settings made of something that was [read]: why it could not
/// be, above what is known, and the settings' own pull to refresh.
class SettingsRead extends StatelessWidget {
  const SettingsRead({super.key, required this.read, required this.onRefresh, required this.children});

  final AsyncValue<Object?> read;
  final Future<Object?> Function() onRefresh;
  final List<Widget> children;

  /// The settings say it: a refresh that fails is not an error of the page.
  Future<void> _refresh() async {
    try {
      await onRefresh();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) => SettingsRefreshHook(
    onRefresh: _refresh,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (read.error case final error? when !read.isLoading) SettingsError(errorText(error), onRetry: _refresh),
        ...children,
      ],
    ),
  );
}
