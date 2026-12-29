import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:markdown_widget/markdown_widget.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momentum/models/project.dart';
import 'package:momentum/notifiers/project_notifier.dart';

/// Markdown editor/viewer for a project's notes.
///
/// Edits are debounced and persisted to the project's `notes` column.
class ProjectNotesScreen extends ConsumerStatefulWidget {
  const ProjectNotesScreen(this.project, {super.key});

  final Project project;

  @override
  ConsumerState<ProjectNotesScreen> createState() =>
      _ProjectNotesScreenState();
}

class _ProjectNotesScreenState extends ConsumerState<ProjectNotesScreen> {
  late final TextEditingController _controller;
  bool _isEditing = false;
  Timer? _saveDebounce;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.project.notes);
    _controller.addListener(_onChanged);
  }

  @override
  void didUpdateWidget(ProjectNotesScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Sync external changes (e.g. restore from backup) that happen while
    // the user is not editing.
    if (!_isEditing && widget.project.notes != _controller.text) {
      _controller.text = widget.project.notes;
    }
  }

  @override
  void deactivate() {
    // Flush pending edits before the screen is removed from the tree.
    _saveDebounce?.cancel();
    _flush();
    super.deactivate();
  }

  @override
  void dispose() {
    _controller.removeListener(_onChanged);
    _controller.dispose();
    super.dispose();
  }

  void _onChanged() {
    _saveDebounce?.cancel();
    _saveDebounce = Timer(const Duration(milliseconds: 600), _flush);
  }

  void _flush() {
    if (!mounted) return;
    ref
        .read(projectProvider(widget.project.id!).notifier)
        .saveNotes(_controller.text);
  }

  void _toggleMode() {
    if (_isEditing) {
      _saveDebounce?.cancel();
      _flush();
    }
    setState(() => _isEditing = !_isEditing);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final insets = MediaQuery.paddingOf(context);

    return Column(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(
            24 + insets.left,
            10,
            12 + insets.right,
            6,
          ),
          child: Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    _isEditing ? 'Editing' : 'Preview',
                    style: TextStyle(
                      fontFamily: 'IBMPlexMono',
                      fontSize: 10,
                      letterSpacing: 1.2,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
              TextButton(
                onPressed: _toggleMode,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(_isEditing ? Icons.visibility : Icons.edit_outlined,
                        size: 16),
                    const SizedBox(width: 4),
                    Text(_isEditing ? 'Preview' : 'Edit'),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: _isEditing ? _buildEditor(cs) : _buildPreview(cs, insets),
        ),
      ],
    );
  }

  Widget _buildEditor(ColorScheme cs) {
    final insets = MediaQuery.paddingOf(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        24 + insets.left,
        0,
        24 + insets.right,
        insets.bottom + 80,
      ),
      child: TextField(
        controller: _controller,
        maxLines: null,
        expands: true,
        textAlignVertical: TextAlignVertical.top,
        textCapitalization: TextCapitalization.sentences,
        keyboardType: TextInputType.multiline,
        style: TextStyle(
          fontSize: 14,
          height: 1.6,
          color: cs.onSurface,
        ),
        decoration: InputDecoration(
          hintText: 'Write notes in Markdown…',
          hintStyle: TextStyle(color: cs.onSurfaceVariant),
          filled: true,
          fillColor: cs.surfaceContainerLow,
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: cs.outline),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: cs.primary),
          ),
        ),
      ),
    );
  }

  Widget _buildPreview(ColorScheme cs, EdgeInsets insets) {
    if (_controller.text.trim().isEmpty) {
      return const EmptyNotesState();
    }

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        24 + insets.left,
        0,
        24 + insets.right,
        insets.bottom + 80,
      ),
      child: MarkdownBlock(
        data: _controller.text,
        selectable: true,
      ),
    );
  }
}

class EmptyNotesState extends StatelessWidget {
  const EmptyNotesState({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Text(
          'No notes yet. Switch to Edit to start writing.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 14,
            color: cs.onSurfaceVariant.withValues(alpha: 0.4),
            height: 1.6,
          ),
        ),
      ),
    );
  }
}
