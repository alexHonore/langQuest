import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/content/content_models.dart';
import '../../l10n/l10n.dart';
import '../learn/learn_content.dart';
import '../learn/learn_widgets.dart';
import 'episode.dart';

class WriteReply extends StatefulWidget {
  const WriteReply({super.key, required this.turn, this.goal, this.flexible, this.target});
  final MissionLearnPlan? flexible;
  final Expression? target;
  final String? goal;
  final EpisodeTurn turn;
  @override
  State<WriteReply> createState() => _WriteReplyState();
}

class _WriteReplyState extends State<WriteReply> {
  final _text = TextEditingController();
  bool _different = false, _compare = false;
  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _submit() {
    final match = widget.turn.match(_text.text, flexible: widget.flexible);
    if (match == null) {
      setState(() => _different = true);
      return;
    }
    Navigator.pop(context, match);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final plan = widget.flexible;
    final target = widget.target ?? widget.turn.model;
    final compare = plan != null && _different && normalizeForCompare(_text.text).isNotEmpty;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(context).bottom + 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.goal ?? l.storyModelType),
            const SizedBox(height: 14),
            TextField(
              controller: _text,
              autofocus: true,
              onSubmitted: (_) => _submit(),
              onChanged: (_) {
                if (_different) {
                  setState(() {
                    _different = false;
                    _compare = false;
                  });
                }
              },
              decoration: InputDecoration(
                hintText: l.callTypeHint,
                errorMaxLines: 3,
                errorText: _different ? (compare ? l.otherWording : l.storyMismatch) : null,
                suffixIcon: IconButton(tooltip: l.journeySend, onPressed: _submit, icon: const Icon(LucideIcons.send)),
              ),
            ),
            if (compare && !_compare)
              TextButton.icon(
                onPressed: () {
                  FocusScope.of(context).unfocus();
                  setState(() => _compare = true);
                },
                icon: const Icon(LucideIcons.languages),
                label: Text(l.compareExample),
              )
            else if (compare && _compare) ...[
              const SizedBox(height: 14),
              Text(l.exampleResponse, style: Theme.of(context).textTheme.labelLarge),
              TargetText(expression: target, track: plan.track, fontSize: 19),
              Text(plan.shortMeaningOf(target)),
              const SizedBox(height: 10),
              OutlinedButton(onPressed: () => Navigator.pop(context, target), child: Text(l.sameIdea)),
            ],
          ],
        ),
      ),
    );
  }
}
