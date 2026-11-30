import 'package:flutter/material.dart';

import '../../core/models/models.dart';
import '../../core/services/state_service.dart';
import '../../shared/components/margin_ui.dart';
import '../../shared/components/task_tile.dart';
import '../../theme/colors.dart';
import '../../theme/typography.dart';

class PrioritiesScreen extends StatelessWidget {
  final ValueChanged<Project> onSelectProject;

  const PrioritiesScreen({super.key, required this.onSelectProject});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: StateService.instance,
      builder: (context, _) {
        final state = StateService.instance;
        final focus = state.currentFocusProject;
        final others =
            state.projects.where((p) => p.id != focus?.id).toList();
        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        final dueNow = state.tasks
            .where(
              (t) =>
                  !t.isCompleted &&
                  t.dueDate != null &&
                  !t.dueDate!.isAfter(today.add(const Duration(days: 1))),
            )
            .toList()
          ..sort((a, b) => a.dueDate!.compareTo(b.dueDate!));

        return Scaffold(
          backgroundColor: MarginColors.canvas,
          appBar: AppBar(
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_rounded),
              tooltip: 'Back',
              onPressed: () => Navigator.maybePop(context),
            ),
            title: Text('Focus', style: MarginTypography.headingSmall),
          ),
          body: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'What needs attention',
                        style: MarginTypography.displaySmall,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Based only on due dates and open work stored on this device.',
                        style: MarginTypography.bodySmall,
                      ),
                      const SizedBox(height: 22),
                      MarginSectionHeader(
                        title: 'Due now',
                        detail: dueNow.isEmpty
                            ? 'Nothing overdue or due today'
                            : '${dueNow.length}',
                      ),
                      if (dueNow.isEmpty)
                        Text(
                          'No task is due today or overdue. You can still work on anything below.',
                          style: MarginTypography.bodySmall,
                        )
                      else
                        ...dueNow.take(6).map(
                              (task) => TaskTile(
                                task: task,
                                onToggle: () =>
                                    state.toggleTaskCompletion(task.id),
                              ),
                            ),
                      const SizedBox(height: 28),
                      MarginSectionHeader(
                        title: 'Primary focus',
                        detail: focus == null ? 'Not chosen yet' : null,
                      ),
                      if (focus == null)
                        MarginCard(
                          color: MarginColors.surfaceInset,
                          child: Text(
                            others.isEmpty
                                ? 'You have no projects yet. A project is created only when you choose to structure a thought.'
                                : 'Pick a project below to keep it in view.',
                            style: MarginTypography.bodySmall,
                          ),
                        )
                      else
                        _FocusCard(
                          project: focus,
                          tasks: state.tasks,
                          onOpen: () => onSelectProject(focus),
                        ),
                      if (others.isNotEmpty) ...[
                        const SizedBox(height: 28),
                        const MarginSectionHeader(title: 'Other workstreams'),
                        ...others.map(
                          (project) => _ProjectRow(
                            project: project,
                            tasks: state.tasks,
                            onOpen: () => onSelectProject(project),
                            onFocus: () {
                              state.setFocusProject(project.id);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Primary focus is now ${project.name}.',
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _FocusCard extends StatelessWidget {
  final Project project;
  final List<TaskItem> tasks;
  final VoidCallback onOpen;

  const _FocusCard({
    required this.project,
    required this.tasks,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final progress = marginProjectProgress(project, tasks);
    final open = tasks
        .where((t) => t.projectId == project.id && !t.isCompleted)
        .toList();
    final next = open.isNotEmpty ? open.first : null;

    return MarginCard(
      onTap: onOpen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: MarginColors.lavenderGhost,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.bolt_outlined,
                  size: 17,
                  color: MarginColors.lavender,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      project.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: MarginTypography.bodyMediumBold,
                    ),
                    Text(
                      [
                        if (progress != null)
                          '${(progress * 100).round()}% complete',
                        '${open.length} open',
                        if (project.dueDate != null)
                          'target ${marginRelativeDate(project.dueDate!)}',
                      ].join(' · '),
                      style: MarginTypography.micro,
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.arrow_forward_rounded,
                size: 16,
                color: MarginColors.textMuted,
              ),
            ],
          ),
          if (project.description.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              project.description,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: MarginTypography.bodySmall,
            ),
          ],
          if (next != null) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(
                  Icons.arrow_right_rounded,
                  size: 17,
                  color: MarginColors.lavenderMuted,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    next.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: MarginTypography.bodySmall.copyWith(
                      color: MarginColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (progress != null) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 4,
                backgroundColor: MarginColors.surfaceHover,
                valueColor: const AlwaysStoppedAnimation<Color>(
                  MarginColors.lavenderMuted,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ProjectRow extends StatelessWidget {
  final Project project;
  final List<TaskItem> tasks;
  final VoidCallback onOpen;
  final VoidCallback onFocus;

  const _ProjectRow({
    required this.project,
    required this.tasks,
    required this.onOpen,
    required this.onFocus,
  });

  @override
  Widget build(BuildContext context) {
    final progress = marginProjectProgress(project, tasks);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
          child: Row(
            children: [
              const Icon(
                Icons.folder_outlined,
                size: 16,
                color: MarginColors.textMuted,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      project.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: MarginTypography.bodySmall.copyWith(
                        color: MarginColors.textPrimary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    Text(
                      progress == null
                          ? 'No tasks yet'
                          : '${(progress * 100).round()}% complete',
                      style: MarginTypography.micro,
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: onFocus,
                child: const Text('Focus'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
