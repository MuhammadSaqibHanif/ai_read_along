import 'package:flutter/widgets.dart';

/// Calls [onBackground] when the user leaves the app or locks the phone.
class BackgroundWatcher with WidgetsBindingObserver {
  /// Starts to watch.
  BackgroundWatcher(this.onBackground) {
    WidgetsBinding.instance.addObserver(this);
  }

  /// What to do then.
  final VoidCallback onBackground;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) onBackground();
  }

  /// Stops to watch.
  void dispose() => WidgetsBinding.instance.removeObserver(this);
}
