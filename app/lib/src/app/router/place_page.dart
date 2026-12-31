import 'package:flutter/material.dart';

import '../../design/widgets/app_sheet.dart';
import 'app_place.dart';

/// A page of a place: a page of the platform where it has the screen for
/// itself, and just there where it stands beside its list.
class PlacePage<T> extends Page<T> {
  const PlacePage({required this.child, super.key, super.name});

  final Widget child;

  @override
  Route<T> createRoute(BuildContext context) => _PlaceRoute<T>(this);
}

class _PlaceRoute<T> extends PageRoute<T> with MaterialRouteTransitionMixin<T> {
  _PlaceRoute(PlacePage<T> page) : super(settings: page);

  bool get _beside => navigator?.context.getInheritedWidgetOfExactType<PlaceScope>()?.layout == PlaceLayout.split;

  @override
  Duration get transitionDuration => _beside ? Duration.zero : super.transitionDuration;

  @override
  Widget buildContent(BuildContext context) => (settings as PlacePage<T>).child;

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => PlaceScope.isSplit(context) ? child : super.buildTransitions(context, animation, secondaryAnimation, child);

  @override
  bool get maintainState => true;
}

/// A page that a phone shows as a sheet over the whole screen: pulling it down
/// puts it away.
class SheetPage<T> extends Page<T> {
  const SheetPage({required this.child, super.key, super.name});

  final Widget child;

  @override
  Route<T> createRoute(BuildContext context) => appSheetRoute<T>(
    context,
    Builder(builder: (context) => (ModalRoute.settingsOf(context)! as SheetPage<dynamic>).child),
    settings: this,
    // It has the way back of a page.
    showDragHandle: false,
    heightFactor: 1,
    aboveKeyboard: false,
  );
}
