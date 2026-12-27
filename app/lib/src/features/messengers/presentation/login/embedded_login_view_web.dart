import 'package:flutter/widgets.dart';

import 'embedded_login.dart';

/// Whether this build can sign in inside the app: never on the web (no cookie access).
bool get embeddedLoginSupported => false;

class EmbeddedLoginView extends StatelessWidget {
  const EmbeddedLoginView({
    super.key,
    this.height = 480,
    required this.plan,
    required this.networkName,
    required this.onResult,
    required this.onCancel,
    required this.onPaste,
  });
  final double height;
  final EmbedPlan plan;
  final String networkName;
  final void Function(Map<String, String> values) onResult;
  final VoidCallback onCancel;
  final VoidCallback onPaste;

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
