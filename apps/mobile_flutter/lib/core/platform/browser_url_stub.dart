import 'mobile.dart';

// The native app always opens the same edition as the unprefixed web URL.
bool configureAdventureUrl() => isNativeMobile;

void replaceBrowserUrl(String url) {}
