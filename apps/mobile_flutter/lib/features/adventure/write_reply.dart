import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../l10n/l10n.dart';
import 'episode.dart';

class WriteReply extends StatefulWidget {
  const WriteReply({super.key, required this.turn, this.goal});
  final String? goal;
  final EpisodeTurn turn;
  @override
  State<WriteReply> createState() => _WriteReplyState();
}

class _WriteReplyState extends State<WriteReply> {
  final _text = TextEditingController();
  bool _different = false;
  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _submit() {
    final match = widget.turn.match(_text.text);
    if (match == null) {
      setState(() => _different = true);
      return;
    }
    Navigator.pop(context, match);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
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
              decoration: InputDecoration(
                hintText: l.callTypeHint,
                errorMaxLines: 3,
                errorText: _different ? l.storyMismatch : null,
                suffixIcon: IconButton(tooltip: l.journeySend, onPressed: _submit, icon: const Icon(LucideIcons.send)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
