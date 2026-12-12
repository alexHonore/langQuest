import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Until when LangQuest's AI rests on this account, once the server has said so (`ApiException.aiRestsUntil`): the
/// account's AI use this month reached the monthly cap, and the AI is back on the 1st. Null while nothing says it
/// rests. Kept in memory only: after a restart, the first refused request says it again.
///
/// No amount or count goes with it, anywhere: the learner only sees when the AI is back.
class AiRest extends Notifier<DateTime?> {
  @override
  DateTime? build() => null;

  /// Whether the AI still rests at [now].
  bool restingAt(DateTime now) {
    final until = state;
    return until != null && now.isBefore(until);
  }

  void restUntil(DateTime until) => state = until;
}

final aiRestProvider = NotifierProvider<AiRest, DateTime?>(AiRest.new);
