import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class MomentumField extends StatelessWidget {
  const MomentumField({
    required this.controller,
    required this.label,
    this.autofocus = false,
    this.maxLines = 1,
    this.textCapitalization = TextCapitalization.sentences,
    this.keyBoardType,
    this.textInputAction,
    this.errorText,
    super.key,
  });

  final TextEditingController controller;
  final String label;
  final bool autofocus;
  final int maxLines;
  final String? errorText;
  final TextInputType? keyBoardType;
  final TextInputAction? textInputAction;
  final TextCapitalization textCapitalization;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isMultiline = maxLines > 1;
    final effectiveAction =
        textInputAction ??
        (isMultiline ? TextInputAction.newline : TextInputAction.next);

    return TextField(
      controller: controller,
      autofocus: autofocus,
      maxLines: maxLines,
      keyboardType:
          keyBoardType ??
          (isMultiline ? TextInputType.multiline : TextInputType.text),
      textInputAction: effectiveAction,
      textCapitalization: textCapitalization,
      style: TextStyle(fontSize: 14, color: cs.onSurface),
      decoration: InputDecoration(
        labelText: label,
        errorText: errorText,
        labelStyle: TextStyle(color: cs.onSurfaceVariant),
        filled: true,
        fillColor: cs.surfaceContainerHighest,
        errorStyle: TextStyle(color: cs.error),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: cs.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: cs.primary),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: cs.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: cs.error),
        ),
      ),
    );
  }
}

class MomentumDateSelector extends ConsumerStatefulWidget {
  final ValueChanged<DateTime> onDateSelected;
  final String? errorText;
  final DateTime? initialDate;

  const MomentumDateSelector({
    required this.onDateSelected,
    this.initialDate,
    this.errorText = '',
    super.key,
  });

  @override
  ConsumerState<MomentumDateSelector> createState() =>
      _MomentumDateSelectorState();
}

class _MomentumDateSelectorState extends ConsumerState<MomentumDateSelector> {
  DateTime? _selectedDate;

  @override
  void initState() {
    super.initState();
    // Initialize with a date if passed from the parent
    _selectedDate = widget.initialDate;
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );

    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
      });
      // Send the selected date back up to the parent
      widget.onDateSelected(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dateText = _selectedDate == null
        ? 'Select Date'
        : '${_selectedDate!.year}-${_selectedDate!.month.toString().padLeft(2, '0')}-${_selectedDate!.day.toString().padLeft(2, '0')}';

    return ListTile(
      title: const Text('Date'),
      subtitle: Text(dateText),
      trailing: const Icon(Icons.calendar_today),
      onTap: () => _selectDate(context),
    );
  }
}

class SaveButton extends StatelessWidget {
  final String saveText;
  final bool saving;
  final Future<bool> Function() save;
  final String successMessage;

  const SaveButton({
    required this.saveText,
    required this.saving,
    required this.save,
    required this.successMessage,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        onPressed: () async {
          if (saving) return;

          if (await save()) {
            if (!context.mounted) return;

            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text(successMessage)));
          }
        },
        style: FilledButton.styleFrom(
          backgroundColor: cs.primary,
          foregroundColor: cs.onPrimary,
          disabledBackgroundColor: cs.primary.withValues(alpha: 0.4),
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: Text(
          saving ? 'Saving…' : saveText,
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            letterSpacing: 0.04,
          ),
        ),
      ),
    );
  }
}

Future<bool?> confirmDelete(BuildContext context, {String item = 'project'}) {
  final cs = Theme.of(context).colorScheme;

  return showDialog<bool>(
    context: context,
    builder: (BuildContext context) {
      return AlertDialog(
        title: const Text('Confirm Delete'),
        content: Text('Are you sure you want to delete this $item?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false), // Returns false
            style: TextButton.styleFrom(
              foregroundColor: cs.onSurface,
              backgroundColor: cs.secondary,
            ),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true), // Returns true
            style: TextButton.styleFrom(
              foregroundColor: cs.onSurface,
              backgroundColor: cs.error,
            ),
            child: const Text('Delete'),
          ),
        ],
      );
    },
  );
}
