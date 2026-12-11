import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/app_state.dart';
import '../../core/services/learner_state.dart';
import '../../l10n/l10n.dart';

/// Settings › the learner's first name: saved when the field is left or submitted (an empty one forgets it).
class FirstNameField extends ConsumerStatefulWidget {
  const FirstNameField({super.key});

  @override
  ConsumerState<FirstNameField> createState() => _FirstNameFieldState();
}

class _FirstNameFieldState extends ConsumerState<FirstNameField> {
  late final TextEditingController _controller;
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: ref.read(appStateProvider).learner.firstName ?? '');
    _focus.addListener(() {
      if (!_focus.hasFocus) _save();
    });
  }

  @override
  void dispose() {
    _focus.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final saved = ref.read(appStateProvider).learner.firstName ?? '';
    if (cleanFirstName(_controller.text) == cleanFirstName(saved)) return;
    ref.read(appStateProvider.notifier).setFirstName(_controller.text);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return TextField(
      controller: _controller,
      focusNode: _focus,
      textCapitalization: TextCapitalization.words,
      autofillHints: const [AutofillHints.givenName],
      inputFormatters: [LengthLimitingTextInputFormatter(maxFirstNameLength)],
      decoration: InputDecoration(labelText: l10n.firstNameHint, helperText: l10n.firstNameNote, helperMaxLines: 2, border: const OutlineInputBorder()),
      onSubmitted: (_) => _save(),
    );
  }
}
