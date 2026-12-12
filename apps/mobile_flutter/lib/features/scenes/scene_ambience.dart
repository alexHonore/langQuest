import '../../core/audio/ambience.dart';
import 'scene_models.dart';

/// The ambience of a painted place; none for the quiet ones (an office, a clinic).
Ambience? ambienceOf(SceneId id) => switch (id) {
  SceneId.cafe => Ambience.cafe,
  SceneId.restaurant => Ambience.restaurant,
  SceneId.street => Ambience.street,
  SceneId.market => Ambience.market,
  SceneId.park => Ambience.park,
  SceneId.station => Ambience.station,
  SceneId.airport => Ambience.airport,
  SceneId.transit => Ambience.transit,
  SceneId.home => Ambience.home,
  SceneId.gathering => Ambience.gathering,
  SceneId.office || SceneId.clinic => null,
};
