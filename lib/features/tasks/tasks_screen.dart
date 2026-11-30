import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../../core/models/models.dart';
import '../../core/services/state_service.dart';
import '../../shared/components/empty_state.dart';
import '../../shared/components/margin_ui.dart';
import '../../shared/components/task_tile.dart';
import '../../theme/colors.dart';
import '../../theme/typography.dart';

class TasksScreen extends StatefulWidget {
  final VoidCallback onOpenPriorities;

  const TasksScreen({super.key, required this.onOpenPriorities});

  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen> {
  static const _uuid = Uuid();
  static const _horizons = [
    'Now',
    'Today',
    'Upcoming',
    'Projects',
    'Later',
    'Done',
  ];

  String _horizon = 'Now';

  bool _isToday(DateTime date) {
    final now = DateTime.now();
    return date.year == now.year &&
        date.month == now.month &&
        date.day == now.day;
  }

  bool _isOverdue(TaskItem task) {
    if (task.isCompleted || task.dueDate == null) return false;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return task.dueDate!.isBefore(today);
  }

  List<TaskItem> _tasksFor(String horizon, List<TaskItem> all) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final weekEnd = today.add(const Duration(days: 7));

    switch (horizon) {
      case 'Now':
        return all
            .where(
              (t) =>
                  !t.isCompleted &&
                  t.dueDate != null &&
                  !t.dueDate!.isAfter(today.add(const Duration(days: 1))),
            )
            .toList()
          ..sort((a, b) => a.dueDate!.compareTo(b.dueDate!));
      case 'Today':
        return all
            .where(
              (t) =>
                  !t.isCompleted &&
                  t.dueDate != null &&
                  _isToday(t.dueDate!),
            )
            .toList();
      case 'Upcoming':
        return all
            .where(
              (t) =>
                  !t.isCompleted &&
                  t.dueDate != null &&
                  t.dueDate!.isAfter(today.add(const Duration(days: 1))) &&
                  t.dueDate!.isBefore(weekEnd),
            )
            .toList()
          ..sort((a, b) => a.dueDate!.compareTo(b.dueDate!));
      case 'Later':
        return all
            .where(
              (t) =>
                  !t.isCompleted &&
                  (t.dueDate == null || !t.dueDate!.isBefore(weekEnd)),
            )
            .toList();
      case 'Done':
        return all.where((t) => t.isCompleted).toList()
          ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      default:
        return all.where((t) => !t.isCompleted).toList();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: StateService.instance,
      builder: (context, _) {
        final state = StateService.instance;
        final all = state.tasks;
        final open = all.where((t) => !t.isCompleted).length;
        final overdue = all.where(_isOverdue).length;
        final tasks = _tasksFor(_horizon, all);

        return Scaffold(
          backgroundColor: MarginColors.canvas,
          appBar: AppBar(
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_rounded),
              tooltip: 'Back',
              onPressed: () => Navigator.maybePop(context),
            ),
            title: Text('Tasks', style: MarginTypography.headingSmall),
            actions: [
              IconButton(
                onPressed: widget.onOpenPriorities,
                tooltip: 'Focus',
                icon: const Icon(Icons.bolt_outlined, size: 20),
              ),
              const SizedBox(width: 6),
            ],
          ),
          body: SafeArea(
            top: false,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          all.isEmpty
                              ? 'No tasks yet'
                              : '$open open${overdue > 0 ? ' · $overdue overdue' : ''}',
                          style: MarginTypography.bodySmall,
                        ),
                      ),
                      FilledButton.icon(
                        onPressed: () => _addTask(context),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 40),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                        ),
                        icon: const Icon(Icons.add_rounded, size: 17),
                        label: const Text('Add task'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 38,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    itemCount: _horizons.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 6),
                    itemBuilder: (context, index) {
                      final horizon = _horizons[index];
                      return ChoiceChip(
                        label: Text(horizon),
                        selected: _horizon == horizon,
                        onSelected: (_) => setState(() => _horizon = horizon),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 6),
                Expanded(
                  child: all.isEmpty
                      ? Center(
                          child: EmptyStateWidget(
                            type: EmptyStateType.noTasks,
                            actionLabel: 'Add a task',
                            onActionTap: () => _addTask(context),
                          ),
                        )
                      : _horizon == 'Projects'
                          ? _ProjectsGrouped(
                              tasks: tasks,
                              onToggle: state.toggleTaskCompletion,
                              onTap: (task) => _taskSheet(context, task),
                            )
                          : tasks.isEmpty
                              ? Center(
                                  child: Padding(
                                    padding: const EdgeInsets.all(24),
                                    child: Text(
                                      _horizon == 'Done'
                                          ? 'Nothing completed yet.'
                                          : 'Nothing here. Tasks appear when they have a real due date.',
                                      textAlign: TextAlign.center,
                                      style: MarginTypography.bodySmall,
                                    ),
                                  ),
                                )
                              : ListView.separated(
                                  padding:
                                      const EdgeInsets.fromLTRB(20, 6, 20, 40),
                                  itemCount: tasks.length,
                                  separatorBuilder: (_, _) => const Divider(
                                    height: 1,
                                    color: MarginColors.borderSubtle,
                                  ),
                                  itemBuilder: (context, index) {
                                    final task = tasks[index];
                                    return TaskTile(
                                      key: ValueKey(task.id),
                                      task: task,
                                      onToggle: () =>
                                          state.toggleTaskCompletion(task.id),
                                      onTap: () => _taskSheet(context, task),
                                    );
                                  },
                                ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _addTask(BuildContext context) async {
    final titleController = TextEditingController();
    TaskPriority priority = TaskPriority.medium;
    DateTime? dueDate;
    String? projectId;

    final added = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => MarginSheet(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('New task', style: MarginTypography.headingSmall),
              const SizedBox(height: 4),
              Text(
                'A task can stand alone. No project or due date is required.',
                style: MarginTypography.bodySmall,
              ),
              const SizedBox(height: 14),
              TextField(
                controller: titleController,
                autofocus: true,
                textInputAction: TextInputAction.done,
                decoration: const InputDecoration(
                  labelText: 'Task',
                  hintText: 'One concrete action',
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<TaskPriority>(
                      initialValue: priority,
                      decoration: const InputDecoration(labelText: 'Priority'),
                      dropdownColor: MarginColors.surfaceHigh,
                      items: const [
                        DropdownMenuItem(
                          value: TaskPriority.low,
                          child: Text('Low'),
                        ),
                        DropdownMenuItem(
                          value: TaskPriority.medium,
                          child: Text('Medium'),
                        ),
                        DropdownMenuItem(
                          value: TaskPriority.high,
                          child: Text('High'),
                        ),
                      ],
                      onChanged: (value) => setSheetState(
                        () => priority = value ?? TaskPriority.medium,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<String?>(
                      initialValue: projectId,
                      decoration: const InputDecoration(labelText: 'Project'),
                      dropdownColor: MarginColors.surfaceHigh,
                      hint: const Text('None'),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('None'),
                        ),
                        ...StateService.instance.projects.map(
                          (p) => DropdownMenuItem<String?>(
                            value: p.id,
                            child: Text(
                              p.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ],
                      onChanged: (value) =>
                          setSheetState(() => projectId = value),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: () async {
                      final now = DateTime.now();
                      final picked = await showDatePicker(
                        context: ctx,
                        initialDate: dueDate ?? now,
                        firstDate: now.subtract(const Duration(days: 1)),
                        lastDate: now.add(const Duration(days: 3650)),
                      );
                      if (picked == null) return;
                      setSheetState(() => dueDate = picked);
                    },
                    icon: const Icon(Icons.schedule_rounded, size: 16),
                    label: Text(
                      dueDate == null
                          ? 'No due date'
                          : 'Due ${marginRelativeDate(dueDate!)}',
                    ),
                  ),
                  if (dueDate != null) ...[
                    const SizedBox(width: 6),
                    IconButton(
                      onPressed: () => setSheetState(() => dueDate = null),
                      tooltip: 'Remove due date',
                      icon: const Icon(Icons.close_rounded, size: 17),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  const Spacer(),
                  TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () {
                      if (titleController.text.trim().isEmpty) return;
                      Navigator.pop(ctx, true);
                    },
                    child: const Text('Add task'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    if (added != true || titleController.text.trim().isEmpty) return;
    final project = StateService.instance.projects
        .where((p) => p.id == projectId)
        .firstOrNull;
    try {
      await StateService.instance.addTask(
        TaskItem(
          id: 'task_${_uuid.v4()}',
          title: titleController.text.trim(),
          priority: priority,
          dueDate: dueDate,
          projectId: project?.id,
          projectName: project?.name,
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not add the task. $e')),
      );
    }
  }

  Future<void> _taskSheet(BuildContext context, TaskItem task) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => MarginSheet(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(task.title, style: MarginTypography.headingSmall),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                if (task.projectName != null)
                  MarginTag(
                    label: task.projectName!,
                    color: MarginColors.lavender,
                    icon: Icons.folder_outlined,
                  ),
                if (task.dueDate != null)
                  MarginTag(
                    label: marginRelativeDate(task.dueDate!),
                    color: _isOverdue(task)
                        ? MarginColors.peach
                        : MarginColors.textSecondary,
                    icon: Icons.schedule_rounded,
                  ),
                MarginTag(
                  label: task.priority.name,
                  color: marginPriorityColor(task.priority),
                ),
              ],
            ),
            if (task.description != null &&
                task.description!.trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(task.description!, style: MarginTypography.bodySmall),
            ],
            const SizedBox(height: 16),
            ListTile(
              leading: Icon(
                task.isCompleted
                    ? Icons.undo_rounded
                    : Icons.check_circle_outline_rounded,
              ),
              title: Text(
                task.isCompleted ? 'Mark incomplete' : 'Mark complete',
              ),
              onTap: () => Navigator.pop(ctx, 'toggle'),
            ),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Edit task'),
              onTap: () => Navigator.pop(ctx, 'edit'),
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline_rounded),
              title: const Text('Delete task'),
              textColor: MarginColors.error,
              iconColor: MarginColors.error,
              onTap: () => Navigator.pop(ctx, 'delete'),
            ),
          ],
        ),
      ),
    );
    if (!context.mounted || action == null) return;

    if (action == 'toggle') {
      try {
        await StateService.instance.toggleTaskCompletion(task.id);
      } catch (e) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update the task. $e')),
        );
      }
      return;
    }

    if (action == 'delete') {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Delete this task?'),
          content: const Text('It will be removed from this device.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Keep it'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: TextButton.styleFrom(foregroundColor: MarginColors.error),
              child: const Text('Delete'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
      try {
        await StateService.instance.deleteTask(task.id);
      } catch (e) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not delete the task. $e')),
        );
      }
      return;
    }

    final titleController = TextEditingController(text: task.title);
    final descriptionController =
        TextEditingController(text: task.description ?? '');
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit task'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleController,
                decoration: const InputDecoration(labelText: 'Task'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: descriptionController,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(labelText: 'Detail'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (saved != true || titleController.text.trim().isEmpty) return;
    try {
      await StateService.instance.updateTask(
        task.copyWith(
          title: titleController.text.trim(),
          description: descriptionController.text.trim().isEmpty
              ? null
              : descriptionController.text.trim(),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save the task. $e')),
      );
    }
  }
}

class _ProjectsGrouped extends StatelessWidget {
  final List<TaskItem> tasks;
  final void Function(String) onToggle;
  final void Function(TaskItem) onTap;

  const _ProjectsGrouped({
    required this.tasks,
    required this.onToggle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    if (tasks.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'No open tasks are linked to a project.',
            textAlign: TextAlign.center,
            style: MarginTypography.bodySmall,
          ),
        ),
      );
    }

    final groups = <String, List<TaskItem>>{};
    for (final task in tasks) {
      final key = task.projectName ?? 'No project';
      groups.putIfAbsent(key, () => []).add(task);
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 40),
      children: [
        for (final entry in groups.entries) ...[
          Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 4),
            child: Row(
              children: [
                Icon(
                  entry.key == 'No project'
                      ? Icons.inbox_outlined
                      : Icons.folder_outlined,
                  size: 14,
                  color: MarginColors.textMuted,
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    entry.key,
                    style: MarginTypography.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(
                  '${entry.value.length}',
                  style: MarginTypography.micro,
                ),
              ],
            ),
          ),
          ...entry.value.map(
            (task) => TaskTile(
              key: ValueKey(task.id),
              task: task,
              showProject: false,
              onToggle: () => onToggle(task.id),
              onTap: () => onTap(task),
            ),
          ),
        ],
      ],
    );
  }
}
