import 'package:flutter/material.dart';
import '../../../shared/app_dependencies.dart';
import 'admin_screen.dart';

class AdminCall {
  const AdminCall(this.namespace, this.action, [this.body = const {}]);
  final String namespace;
  final String action;
  final JsonMap body;
  String get label => '$namespace.$action';
}

class AdminPage {
  const AdminPage(
    this.label,
    this.hint,
    this.icon,
    this.selectedIcon, {
    this.calls = const [],
    this.actions = const [],
    this.providers = false,
    this.custom,
  });
  final String label;
  final String hint;
  final IconData icon;
  final IconData selectedIcon;
  final List<AdminCall> calls;
  final List<AdminCall> actions;
  final bool providers;

  /// A page that loads and saves on its own.
  final Widget Function(AppDependencies deps)? custom;

  /// Whether the page leaves loading to itself.
  bool get standalone => providers || custom != null;
}

class AdminSection {
  const AdminSection(this.label, this.pages);
  final String label;
  final List<AdminPage> pages;
}
