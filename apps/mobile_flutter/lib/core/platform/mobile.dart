/// Gate plugin calls on the actual device. Flutter widget tests emulate an
/// Android theme even when running in a desktop VM with no platform channels.
library;

export 'mobile_stub.dart' if (dart.library.io) 'mobile_io.dart';
