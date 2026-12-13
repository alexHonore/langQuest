import '../../core/content/content_models.dart';
import '../../l10n/l10n.dart';
import '../learn/learn_content.dart';

/// The speaker's task is separate from the partner's dialogue. A statement
/// can invite several perfectly reasonable replies, only one of which is
/// being rehearsed. Keep the target-language example behind the hint.
String replyGoal(AppLocalizations l, MissionLearnPlan plan, Expression target) {
  if (plan.track.id == 'english' && plan.mission.blueprintKey == 'friendly_debate') {
    switch (target.key) {
      case 'disagree':
        return l.debateDoubt;
      case 'opinion':
        return l.debatePrefer;
      case 'because':
        return l.debateReason;
      case 'agree':
        return l.debatePoint;
      case 'what_do_you_think':
        return l.debateCommute;
    }
  }
  return l.expressThis(plan.promptMeaningOf(target));
}

/// Accept ordinary variations on the same response, never partial matches
/// ("I'm sure" changes the meaning). These are local practice alternatives.
List<String> equivalentReplies(Expression target) {
  if (target.intentKey != 'disagree_politely' || normalizeForCompare(target.text) != "hmm i'm not so sure about that") return const [];
  return const [
    "I'm not so sure about that.",
    "I'm not sure about that.",
    "I'm not so sure.",
    "I'm not sure I agree.",
    "I'm not sure I agree with you.",
    "I'm not convinced.",
    'I am not so sure about that.',
    'I am not sure about that.',
    'I am not convinced.',
    'I have my doubts.',
    "I don't know about that.",
    "I see your point, but I'm not so sure.",
  ];
}
