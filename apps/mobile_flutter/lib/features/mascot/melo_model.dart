import 'package:flutter/material.dart';

enum MeloState { companion, curious, welcome, happy, celebrate, thinking, error }

class MeloTint {
  final Color body;
  final Color bodyShade;
  final Color belly;
  final Color crest;
  final Color cheek;

  const MeloTint({required this.body, required this.bodyShade, required this.belly, required this.crest, required this.cheek});

  /// Melo's expression system: a green chameleon who welcomes and keeps company, turns blue when curious, lilac while
  /// thinking, warm orange to encourage (a mistake is never red) and purple to celebrate.
  static MeloTint forCourseAndState(String? trackId, MeloState state) => switch (state) {
    MeloState.companion || MeloState.welcome => const MeloTint(
      body: Color(0xFF6DCB86),
      bodyShade: Color(0xFF3E9A63),
      belly: Color(0xFFDFF2B8),
      crest: Color(0xFFFFAC45),
      cheek: Color(0xFFFF9AA2),
    ),
    MeloState.curious => const MeloTint(
      body: Color(0xFF5CC3DC),
      bodyShade: Color(0xFF2F93AE),
      belly: Color(0xFFD4F2F8),
      crest: Color(0xFFFFAC45),
      cheek: Color(0xFFFF9AA2),
    ),
    MeloState.thinking => const MeloTint(
      body: Color(0xFFB6ABF5),
      bodyShade: Color(0xFF8576E0),
      belly: Color(0xFFEEEAFF),
      crest: Color(0xFF44BBD4),
      cheek: Color(0xFFFF9AA2),
    ),
    MeloState.happy || MeloState.error => const MeloTint(
      body: Color(0xFFFFB65C),
      bodyShade: Color(0xFFE08A2A),
      belly: Color(0xFFFFE9C7),
      crest: Color(0xFF6654E8),
      cheek: Color(0xFFFF8A80),
    ),
    MeloState.celebrate => const MeloTint(
      body: Color(0xFF9C8CF2),
      bodyShade: Color(0xFF6E5CD8),
      belly: Color(0xFFE7E2FF),
      crest: Color(0xFFFFAC45),
      cheek: Color(0xFFFF9AA2),
    ),
  };
}
