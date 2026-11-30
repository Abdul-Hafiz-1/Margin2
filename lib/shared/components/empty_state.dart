import 'package:flutter/material.dart';

import 'margin_ui.dart';

enum EmptyStateType {
  emptyJournal,
  noTasks,
  noProjects,
  unclearInput,
  completion,
  quiet,
}

/// Honest empty states. They describe what is actually true and offer one
/// concrete next action instead of decoration.
class EmptyStateWidget extends StatelessWidget {
  final EmptyStateType type;
  final String? title;
  final String? description;
  final String? actionLabel;
  final VoidCallback? onActionTap;

  const EmptyStateWidget({
    super.key,
    required this.type,
    this.title,
    this.description,
    this.actionLabel,
    this.onActionTap,
  });

  @override
  Widget build(BuildContext context) {
    final (icon, defaultTitle, defaultDesc) = switch (type) {
      EmptyStateType.emptyJournal => (
          Icons.edit_note_rounded,
          'Nothing written yet',
          'Capture a thought in your own words. It stays on this device until you choose to analyse or share it.',
        ),
      EmptyStateType.noTasks => (
          Icons.task_alt_rounded,
          'No tasks here',
          'Tasks appear when you approve them from a thought, or when you add one yourself.',
        ),
      EmptyStateType.noProjects => (
          Icons.folder_open_rounded,
          'No projects yet',
          'A project starts with a thought you choose to structure. Nothing is created automatically.',
        ),
      EmptyStateType.unclearInput => (
          Icons.help_outline_rounded,
          'A little more context would help',
          'Add a sentence about what you want to happen next.',
        ),
      EmptyStateType.completion => (
          Icons.check_circle_outline_rounded,
          'All done',
          'Everything in this view is complete.',
        ),
      EmptyStateType.quiet => (
          Icons.nightlight_outlined,
          'Quiet for now',
          'Nothing needs your attention at the moment.',
        ),
    };

    return MarginEmptyState(
      icon: icon,
      title: title ?? defaultTitle,
      description: description ?? defaultDesc,
      actionLabel: actionLabel,
      onAction: onActionTap,
    );
  }
}
