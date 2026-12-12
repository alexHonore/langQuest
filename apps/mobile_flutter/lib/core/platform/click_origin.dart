/// Web can deliver a short physical click as a semantic tap instead of
/// the pointer down/up pair. Native platforms already distinguish the two.
library;

export 'click_origin_stub.dart' if (dart.library.js_interop) 'click_origin_web.dart';
