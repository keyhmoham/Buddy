import 'package:flutter/widgets.dart';

/// Whether the person can see the app: false in the background and in a hidden
/// browser tab. What runs on a clock asks before it does something.
bool get appOnScreen => switch (WidgetsBinding.instance.lifecycleState) {
  AppLifecycleState.hidden || AppLifecycleState.paused || AppLifecycleState.detached => false,
  _ => true,
};
