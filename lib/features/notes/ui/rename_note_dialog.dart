import 'package:flutter/material.dart';

import '../../../core/text_direction.dart';
import '../title_edit.dart';

/// Asks for a new title. [stored] is the note's own title (empty when the
/// title is derived). Returns the text to save, or null when cancelled. An
/// empty result clears the title.
Future<String?> showRenameNoteDialog(BuildContext context, String stored) {
  return showDialog<String>(
    context: context,
    builder: (_) => _RenameNoteDialog(stored: stored),
  );
}

class _RenameNoteDialog extends StatefulWidget {
  const _RenameNoteDialog({required this.stored});

  final String stored;

  @override
  State<_RenameNoteDialog> createState() => _RenameNoteDialogState();
}

class _RenameNoteDialogState extends State<_RenameNoteDialog> {
  late final _controller = TextEditingController(text: widget.stored);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Rename note'),
      content: ValueListenableBuilder<TextEditingValue>(
        valueListenable: _controller,
        builder: (context, value, _) {
          final length = normalizeTitle(value.text).length;
          return TextField(
            key: const Key('rename-field'),
            controller: _controller,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.done,
            textDirection: contentDirection(value.text),
            onSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              border: const OutlineInputBorder(),
              helperText: 'Leave empty to use the first words of the note',
              helperMaxLines: 2,
              counterText: '$length/$kMaxTitleChars',
              errorText: titleEditProblem(value.text),
            ),
          );
        },
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: _controller,
          builder: (context, value, _) => FilledButton(
            onPressed: titleEditProblem(value.text) == null ? _submit : null,
            child: const Text('Save'),
          ),
        ),
      ],
    );
  }

  void _submit() {
    if (titleEditProblem(_controller.text) != null) return;
    Navigator.pop(context, _controller.text);
  }
}
