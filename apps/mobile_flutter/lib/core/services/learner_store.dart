import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'learner_state.dart';

/// Keeps [LearnerState] on the device (SharedPreferences: NSUserDefaults / SharedPreferences / localStorage).
class LearnerStore {
  static const key = 'langquest.learner.v1';
  final SharedPreferences _prefs;

  LearnerStore(this._prefs, {this.adventure = false});

  final bool adventure;
  String get _key => adventure ? 'langquest.learner.new-v' : key;

  String _historyKey(String name) => adventure ? '$name.new-v' : name;
  String? readHistory(String name) => _prefs.getString(_historyKey(name));
  Future<bool> writeHistory(String name, String value) => _prefs.setString(_historyKey(name), value);
  Future<bool> clearHistory(String name) => _prefs.remove(_historyKey(name));

  /// The same preferences, for the account sync's own small ledger.
  SharedPreferences get prefs => _prefs;

  LearnerState load() {
    final saved = _load();
    return adventure ? saved.copyWith(adventure: true, uiLanguage: saved.uiLanguage ?? 'fr') : saved;
  }

  LearnerState _load() {
    final raw = _prefs.getString(_key);
    if (raw == null) return const LearnerState();
    try {
      return LearnerState.fromJson(jsonDecode(raw));
    } on FormatException catch (e) {
      // A damaged entry must not lock the learner out of the app; start fresh and say so in the logs.
      debugPrint('LearnerStore: unreadable saved state ($e); starting from defaults');
      return const LearnerState();
    }
  }

  Future<void> save(LearnerState state) => _prefs.setString(_key, jsonEncode(state.toJson()));

  Future<void> clear() => _prefs.remove(_key);
}

/// Overridden in `main()` (and in tests) with a store over the platform preferences.
final learnerStoreProvider = Provider<LearnerStore>((ref) => throw UnimplementedError('learnerStoreProvider must be overridden'));
