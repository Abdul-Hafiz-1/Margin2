import 'package:flutter/material.dart';

import '../../core/models/models.dart';
import '../../theme/colors.dart';
import '../../theme/spacing.dart';
import '../../theme/typography.dart';
import 'margin_ui.dart';

/// One readable task row. Completion is the only primary control; everything
/// else is quiet metadata that is shown only when it actually exists.
class TaskTile extends StatelessWidget {
  final TaskItem task;
  final VoidCallback onToggle;
  final VoidCallback? onTap;
  final bool showProject;

  const TaskTile({
    super.key,
    required this.task,
    required this.onToggle,
    this.onTap,
    this.showProject = true,
  });

  @override
  Widget build(BuildContext context) {
    final due = task.dueDate == null ? null : marginRelativeDate(task.dueDate!);
    final overdue =
        task.dueDate != null &&
        !task.isCompleted &&
        task.dueDate!.isBefore(DateTime.now());
    final metaStyle = MarginTypography.micro.copyWith(
      color: task.isCompleted ? MarginColors.textFaint : MarginColors.textMuted,
    );

    return Semantics(
      button: onTap != null,
      label:
          '${task.title}. ${task.isCompleted ? 'Completed.' : 'Not completed.'}'
          '${task.projectName != null && showProject ? ' Project ${task.projectName}.' : ''}'
          '${due != null ? ' Due $due.' : ''}',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                button: true,
                label: task.isCompleted
                    ? 'Mark ${task.title} incomplete'
                    : 'Mark ${task.title} complete',
                child: Tooltip(
                  message: task.isCompleted
                      ? 'Mark incomplete'
                      : 'Mark complete',
                  child: InkResponse(
                    onTap: onToggle,
                    radius: 22,
                    customBorder: const CircleBorder(),
                    child: Padding(
                      padding: const EdgeInsets.all(2),
                      child: AnimatedContainer(
                        duration: MarginMotion.duration(
                          context,
                          MarginMotion.fast,
                        ),
                        width: 21,
                        height: 21,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: task.isCompleted
                              ? MarginColors.mint
                              : Colors.transparent,
                          border: Border.all(
                            color: task.isCompleted
                                ? MarginColors.mint
                                : MarginColors.textFaint,
                            width: 1.6,
                          ),
                        ),
                        child: task.isCompleted
                            ? const Icon(
                                Icons.check_rounded,
                                size: 13,
                                color: MarginColors.textOnAccent,
                              )
                            : null,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      task.title,
                      style: MarginTypography.bodyMedium.copyWith(
                        color: task.isCompleted
                            ? MarginColors.textFaint
                            : MarginColors.textPrimary,
                        decoration: task.isCompleted
                            ? TextDecoration.lineThrough
                            : null,
                        decorationColor: MarginColors.textFaint,
                        height: 1.4,
                      ),
                    ),
                    if (due != null ||
                        (showProject && task.projectName != null) ||
                        (task.assignee != null &&
                            task.assignee!.isNotEmpty)) ...[
                      const SizedBox(height: 5),
                      Wrap(
                        spacing: 10,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (due != null)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.schedule_rounded,
                                  size: 12,
                                  color: overdue
                                      ? MarginColors.peach
                                      : MarginColors.textFaint,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  due,
                                  style: metaStyle.copyWith(
                                    color: overdue ? MarginColors.peach : null,
                                    fontWeight: overdue
                                        ? FontWeight.w600
                                        : FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          if (showProject && task.projectName != null)
                            Text(
                              task.projectName!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: metaStyle,
                            ),
                          if (task.assignee != null &&
                              task.assignee!.isNotEmpty)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.person_outline_rounded,
                                  size: 12,
                                  color: MarginColors.textFaint,
                                ),
                                const SizedBox(width: 3),
                                Text(task.assignee!, style: metaStyle),
                              ],
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              if (!task.isCompleted && task.priority == TaskPriority.high)
                Padding(
                  padding: const EdgeInsets.only(left: 8, top: 5),
                  child: Container(
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(
                      color: MarginColors.peach,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
