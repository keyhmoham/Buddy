/// What the phone or browser may ask of the player from outside the app: the keys of a headset, the lock screen,
/// a notification.
class SystemControlsActions {
  const SystemControlsActions({required this.play, required this.pause, required this.next, required this.previous});

  final void Function() play;
  final void Function() pause;
  final void Function() next;
  final void Function() previous;
}
