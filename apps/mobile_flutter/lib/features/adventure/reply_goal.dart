import '../../core/content/content_models.dart';
import '../../l10n/l10n.dart';
import '../learn/learn_content.dart';

/// The speaker's task is separate from the partner's dialogue. A statement
/// can invite several perfectly reasonable replies, only one of which is
/// being rehearsed. Keep the target-language example behind the hint.
String replyGoal(AppLocalizations l, MissionLearnPlan plan, Expression target, {bool expert = true}) {
  if (!expert) return l.expressThis(plan.promptMeaningOf(target));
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
  final id = plan.track.id;
  if (plan.mission.blueprintKey == 'friendly_debate' &&
      const {'spanish-latin-american', 'spanish-spain', 'swahili', 'lingala', 'arabic-moroccan'}.contains(id)) {
    if (target.key == 'agree') return l.acknowledge;
    if (target.key == 'disagree') return l.disagree;
  }
  if (plan.mission.blueprintKey == 'lost_luggage' &&
      target.key == 'lost' &&
      const {'russian', 'english', 'chinese-simplified', 'lingala', 'arabic-moroccan', 'spanish-spain'}.contains(id)) {
    return l.lostBag;
  }
  return l.expertIdea(plan.promptMeaningOf(target));
}

/// Reveal just enough to get started, in the script the learner actually
/// reads. A one-word response goes straight to the example on request.
String? replyStarter(Expression line, ScriptDisplay display) {
  if (line.personal) return null;
  final text = writtenAs(display, line.text, line.romanization).lead.trim();
  final parts = text.replaceFirst(RegExp(r'^Hmm,\s+', caseSensitive: false), '').split(RegExp(r'\s+'));
  if (parts.length >= 2) return '${parts.take(parts.length >= 4 ? 2 : 1).join(' ')} …';
  if (RegExp(r'^[\u3400-\u9fff]{4}').hasMatch(text)) return '${text.substring(0, 2)}…';
  return null;
}
