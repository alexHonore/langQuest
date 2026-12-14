import 'dart:io';

import 'package:flutter/widgets.dart';

bool get isNativeMobile => Platform.isIOS || Platform.isAndroid;

/// An async lesson may request its next line just after the app was hidden.
bool get appInBackground => switch (WidgetsBinding.instance.lifecycleState) {
  AppLifecycleState.hidden || AppLifecycleState.paused || AppLifecycleState.detached => true,
  _ => false,
};
