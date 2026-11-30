import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../../core/models/models.dart';
import '../../core/services/inference_service.dart';
import '../../core/services/state_service.dart';
import '../../shared/components/margin_ui.dart';
import '../../shared/components/task_tile.dart';
import '../../theme/colors.dart';
import '../../theme/typography.dart';

class ProjectDetailScreen extends StatefulWidget {
  final Project project;
  final VoidCallback onOpenBlueprint;
  final ValueChanged<JournalEntry>? onOpenSourceThought;

  const ProjectDetailScreen({
    super.key,
    required this.project,
    required this.onOpenBlueprint,
    this.onOpenSourceThought,
  });

  @override
  State<ProjectDetailScreen> createState() => _ProjectDetailScreenState();
}

class _ProjectDetailScreenState extends State<ProjectDetailScreen> {
  static const _uuid = Uuid();
  bool _showCompleted = false;

  Project _current() => StateService.instance.projects
          .where((p) => p.id == widget.project.id)
          .firstOrNull ??
      widget.project;

  Future<void> _summarizeProject(
    BuildContext context,
    Project project,
    List<JournalEntry> journals,
    List<TaskItem> tasks,
    List<Decision> decisions,
  ) async {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );
    try {
      final res = await InferenceService.instance.summarizeSpace(
        spaceName: project.name,
        journals: journals,
        tasks: tasks,
        decisions: decisions,
      );
      if (!context.mounted) return;
      Navigator.pop(context);
      await showModalBottomSheet<void>(
        context: context,
        backgroundColor: MarginColors.surface,
        isScrollControlled: true,
        builder: (ctx) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  res.isAiGenerated
                      ? 'Project summary (Cloud AI)'
                      : 'Project digest (Local)',
                  style: MarginTypography.headingSmall,
                ),
                const SizedBox(height: 10),
                SelectableText(res.summary, style: MarginTypography.bodyMedium),
              ],
            ),
          ),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not summarize project: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: StateService.instance,
      builder: (context, _) {
        final state = StateService.instance;
        final project = _current();
        final tasks = state.tasks.where((t) => t.projectId == project.id).toList()
          ..sort((a, b) {
            if (a.isCompleted != b.isCompleted) return a.isCompleted ? 1 : -1;
            final ad = a.dueDate;
            final bd = b.dueDate;
            if (ad == null && bd == null) return 0;
            if (ad == null) return 1;
            if (bd == null) return -1;
            return ad.compareTo(bd);
          });
        final openTasks = tasks.where((t) => !t.isCompleted).toList();
        final completedTasks = tasks.where((t) => t.isCompleted).toList();
        final progress = marginProjectProgress(project, state.tasks);
        final linkedJournals = state.journalEntries
            .where(
              (j) =>
                  j.linkedProjectId == project.id ||
                  project.linkedJournalIds.contains(j.id) ||
                  j.id == project.sourceJournalId,
            )
            .toList();
        final blueprint = state.blueprints
            .where((b) => b.projectId == project.id)
            .firstOrNull;
        final nextTask = openTasks.isNotEmpty ? openTasks.first : null;
        final shared = project.workspaceId != null &&
            project.workspaceId != 'personal_local';

        return Scaffold(
          backgroundColor: MarginColors.canvas,
          appBar: AppBar(
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_rounded),
              tooltip: 'Back',
              onPressed: () => Navigator.maybePop(context),
            ),
            title: Text('Project', style: MarginTypography.headingSmall),
            actions: [
              IconButton(
                tooltip: 'Summarize project',
                onPressed: () => _summarizeProject(
                  context,
                  project,
                  linkedJournals,
                  tasks,
                  state.decisions
                      .where((d) => d.projectId == project.id)
                      .toList(),
                ),
                icon: const Icon(Icons.summarize_outlined, size: 20),
              ),
              IconButton(
                tooltip: 'Edit project details',
                onPressed: () => _editProject(context, project),
                icon: const Icon(Icons.edit_outlined, size: 20),
              ),
              IconButton(
                tooltip: 'Blueprint',
                onPressed: widget.onOpenBlueprint,
                icon: const Icon(Icons.account_tree_outlined, size: 20),
              ),
              const SizedBox(width: 6),
            ],
          ),
          body: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 44),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          MarginTag(
                            label: project.category.isEmpty
                                ? 'General'
                                : project.category,
                            color: MarginColors.lavender,
                          ),
                          if (project.isArchived)
                            const MarginTag(
                              label: 'Archived',
                              color: MarginColors.textMuted,
                            ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                shared
                                    ? Icons.group_outlined
                                    : Icons.lock_outline_rounded,
                                size: 12,
                                color: shared
                                    ? MarginColors.sky
                                    : MarginColors.mint,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                shared ? 'Shared workspace' : 'Personal',
                                style: MarginTypography.micro.copyWith(
                                  color: shared
                                      ? MarginColors.sky
                                      : MarginColors.mint,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Semantics(
                        header: true,
                        child: Text(project.name,
                            style: MarginTypography.displaySmall),
                      ),
                      if (project.description.trim().isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          project.description,
                          style: MarginTypography.bodyMedium.copyWith(
                            height: 1.65,
                          ),
                        ),
                      ],
                      const SizedBox(height: 20),
                      _ProgressBlock(
                        progress: progress,
                        openCount: openTasks.length,
                        completedCount: completedTasks.length,
                      ),
                      const SizedBox(height: 20),
                      _NextActionCard(
                        nextTask: nextTask,
                        milestone: project.nextMilestone,
                        dueDate: project.dueDate,
                        onToggle: nextTask == null
                            ? null
                            : () => state.toggleTaskCompletion(nextTask.id),
                        onAddTask: () => _addTask(context, project),
                      ),
                      const SizedBox(height: 26),
                      MarginSectionHeader(
                        title: 'Tasks',
                        detail: tasks.isEmpty
                            ? 'None yet'
                            : '${openTasks.length} open · ${completedTasks.length} done',
                        actionLabel: 'Add task',
                        onAction: () => _addTask(context, project),
                      ),
                      if (tasks.isEmpty)
                        _InlineEmpty(
                          icon: Icons.task_alt_rounded,
                          text:
                              'No tasks yet. Add one, or review a thought and keep the tasks that matter.',
                          actionLabel: 'Add the first task',
                          onAction: () => _addTask(context, project),
                        )
                      else ...[
                        ...openTasks.map(
                          (task) => TaskTile(
                            key: ValueKey(task.id),
                            task: task,
                            showProject: false,
                            onToggle: () =>
                                state.toggleTaskCompletion(task.id),
                            onTap: () => _taskOptions(context, task),
                          ),
                        ),
                        if (completedTasks.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          TextButton.icon(
                            onPressed: () => setState(
                              () => _showCompleted = !_showCompleted,
                            ),
                            icon: Icon(
                              _showCompleted
                                  ? Icons.expand_less_rounded
                                  : Icons.expand_more_rounded,
                              size: 17,
                            ),
                            label: Text(
                              _showCompleted
                                  ? 'Hide completed (${completedTasks.length})'
                                  : 'Show completed (${completedTasks.length})',
                            ),
                          ),
                          if (_showCompleted)
                            ...completedTasks.map(
                              (task) => TaskTile(
                                key: ValueKey(task.id),
                                task: task,
                                showProject: false,
                                onToggle: () =>
                                    state.toggleTaskCompletion(task.id),
                                onTap: () => _taskOptions(context, task),
                              ),
                            ),
                        ],
                      ],
                      const SizedBox(height: 26),
                      MarginSectionHeader(
                        title: 'Source thoughts',
                        detail: linkedJournals.isEmpty
                            ? 'None linked'
                            : '${linkedJournals.length}',
                      ),
                      if (linkedJournals.isEmpty)
                        Text(
                          'This project is not linked to a thought yet.',
                          style: MarginTypography.bodySmall,
                        )
                      else
                        ...linkedJournals.map(
                          (entry) => InkWell(
                            onTap: widget.onOpenSourceThought == null
                                ? null
                                : () => widget.onOpenSourceThought!(entry),
                            borderRadius: BorderRadius.circular(10),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: 10,
                                horizontal: 2,
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.notes_rounded,
                                    size: 15,
                                    color: MarginColors.textMuted,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          entry.title.isEmpty
                                              ? 'Untitled thought'
                                              : entry.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: MarginTypography.bodySmall
                                              .copyWith(
                                            color: MarginColors.textPrimary,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                        Text(
                                          marginRelativeDate(entry.createdAt),
                                          style: MarginTypography.micro,
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (widget.onOpenSourceThought != null)
                                    const Icon(
                                      Icons.arrow_forward_rounded,
                                      size: 15,
                                      color: MarginColors.textMuted,
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      const SizedBox(height: 26),
                      MarginSectionHeader(
                        title: 'Decisions',
                        detail: project.decisions.isEmpty
                            ? 'None recorded'
                            : '${project.decisions.length}',
                        actionLabel: 'Record',
                        onAction: () => _addDecision(context, project),
                      ),
                      if (project.decisions.isEmpty)
                        Text(
                          'Decisions are choices you have made about this work. They are not tasks.',
                          style: MarginTypography.bodySmall,
                        )
                      else
                        ...project.decisions.map(
                          (decision) => Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Padding(
                                  padding: EdgeInsets.only(top: 1),
                                  child: Icon(
                                    Icons.check_circle_outline_rounded,
                                    size: 16,
                                    color: MarginColors.mint,
                                  ),
                                ),
                                const SizedBox(width: 9),
                                Expanded(
                                  child: Text(
                                    decision,
                                    style: MarginTypography.bodySmall.copyWith(
                                      color: MarginColors.textPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      if (blueprint != null) ...[
                        const SizedBox(height: 26),
                        MarginSectionHeader(
                          title: 'From the blueprint',
                          detail: 'v${blueprint.version}',
                        ),
                        if (blueprint.milestones.isNotEmpty) ...[
                          Text('Milestones', style: MarginTypography.label),
                          const SizedBox(height: 5),
                          ...blueprint.milestones.map(
                            (milestone) => Padding(
                              padding: const EdgeInsets.only(bottom: 5),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Padding(
                                    padding: EdgeInsets.only(top: 5),
                                    child: Icon(
                                      Icons.flag_outlined,
                                      size: 13,
                                      color: MarginColors.lavenderMuted,
                                    ),
                                  ),
                                  const SizedBox(width: 7),
                                  Expanded(
                                    child: Text(
                                      milestone,
                                      style: MarginTypography.bodySmall,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                        ],
                        if (blueprint.risks.isNotEmpty) ...[
                          Text('Risks', style: MarginTypography.label),
                          const SizedBox(height: 5),
                          ...blueprint.risks.map(
                            (risk) => Padding(
                              padding: const EdgeInsets.only(bottom: 5),
                              child: Text(
                                risk,
                                style: MarginTypography.bodySmall.copyWith(
                                  color: MarginColors.peach,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                        ],
                        if (blueprint.openQuestions.isNotEmpty) ...[
                          Text('Open questions', style: MarginTypography.label),
                          const SizedBox(height: 5),
                          ...blueprint.openQuestions.map(
                            (question) => Padding(
                              padding: const EdgeInsets.only(bottom: 5),
                              child: Text(
                                question,
                                style: MarginTypography.bodySmall,
                              ),
                            ),
                          ),
                        ],
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: TextButton.icon(
                              onPressed: widget.onOpenBlueprint,
                              icon: const Icon(
                                Icons.account_tree_outlined,
                                size: 16,
                              ),
                              label: const Text('Open blueprint'),
                            ),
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

  Future<void> _editProject(BuildContext context, Project project) async {
    final nameController = TextEditingController(text: project.name);
    final objectiveController =
        TextEditingController(text: project.description);
    final milestoneController =
        TextEditingController(text: project.nextMilestone);

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit project'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: const InputDecoration(labelText: 'Name'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: objectiveController,
                minLines: 3,
                maxLines: 6,
                decoration: const InputDecoration(labelText: 'Objective'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: milestoneController,
                decoration:
                    const InputDecoration(labelText: 'Next milestone'),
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

    if (saved != true) return;
    if (nameController.text.trim().isEmpty) return;
    try {
      await StateService.instance.updateProject(
        project.copyWith(
          name: nameController.text.trim(),
          description: objectiveController.text.trim(),
          nextMilestone: milestoneController.text.trim(),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save the project. $e')),
      );
    }
  }

  Future<void> _addTask(BuildContext context, Project project) async {
    final titleController = TextEditingController();
    TaskPriority priority = TaskPriority.medium;
    DateTime? dueDate;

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
              Text('Add a task', style: MarginTypography.headingSmall),
              const SizedBox(height: 4),
              Text(
                'It will belong to ${project.name}. Nothing else is created.',
                style: MarginTypography.bodySmall,
              ),
              const SizedBox(height: 16),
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
                    child: OutlinedButton.icon(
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
                      icon: const Icon(Icons.schedule_rounded, size: 15),
                      label: Text(
                        dueDate == null
                            ? 'No due date'
                            : marginRelativeDate(dueDate!),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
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

    if (added != true) return;
    if (titleController.text.trim().isEmpty) return;

    try {
      await StateService.instance.addTask(
        TaskItem(
          id: 'task_${_uuid.v4()}',
          title: titleController.text.trim(),
          priority: priority,
          dueDate: dueDate,
          projectId: project.id,
          projectName: project.name,
          workspaceId: project.workspaceId,
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not add the task. $e')),
      );
    }
  }

  Future<void> _addDecision(BuildContext context, Project project) async {
    final controller = TextEditingController();
    final added = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Record a decision'),
        content: TextField(
          controller: controller,
          autofocus: true,
          minLines: 2,
          maxLines: 4,
          decoration: const InputDecoration(
            hintText: 'What has been decided?',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Record'),
          ),
        ],
      ),
    );
    if (added != true || controller.text.trim().isEmpty) return;
    try {
      await StateService.instance.updateProject(
        project.copyWith(
          decisions: [...project.decisions, controller.text.trim()],
        ),
      );
      await StateService.instance.addDecision(
        Decision(
          id: 'dec_${_uuid.v4()}',
          projectId: project.id,
          title: controller.text.trim(),
          createdAt: DateTime.now(),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not record the decision. $e')),
      );
    }
  }

  Future<void> _taskOptions(BuildContext context, TaskItem task) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => MarginSheet(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(task.title, style: MarginTypography.headingSmall),
            if (task.description != null && task.description!.trim().isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(task.description!, style: MarginTypography.bodySmall),
              ),
            const SizedBox(height: 16),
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
    if (action == 'delete') {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Delete this task?'),
          content: const Text('This removes the task from this device.'),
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

class _ProgressBlock extends StatelessWidget {
  final double? progress;
  final int openCount;
  final int completedCount;

  const _ProgressBlock({
    required this.progress,
    required this.openCount,
    required this.completedCount,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              progress == null
                  ? 'No tasks yet'
                  : '${(progress! * 100).round()}% complete',
              style: MarginTypography.bodySmall.copyWith(
                color: MarginColors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const Spacer(),
            Text(
              '$completedCount of ${openCount + completedCount} done',
              style: MarginTypography.micro,
            ),
          ],
        ),
        const SizedBox(height: 7),
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(
            value: progress ?? 0,
            minHeight: 4,
            backgroundColor: MarginColors.surfaceHover,
            valueColor: const AlwaysStoppedAnimation<Color>(
              MarginColors.lavenderMuted,
            ),
          ),
        ),
      ],
    );
  }
}

class _NextActionCard extends StatelessWidget {
  final TaskItem? nextTask;
  final String milestone;
  final DateTime? dueDate;
  final VoidCallback? onToggle;
  final VoidCallback onAddTask;

  const _NextActionCard({
    required this.nextTask,
    required this.milestone,
    required this.dueDate,
    required this.onToggle,
    required this.onAddTask,
  });

  @override
  Widget build(BuildContext context) {
    return MarginCard(
      color: MarginColors.surfaceInset,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Next action', style: MarginTypography.label),
          const SizedBox(height: 8),
          if (nextTask == null)
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Nothing open. Add the next concrete step when you are ready.',
                    style: MarginTypography.bodySmall,
                  ),
                ),
                TextButton(
                  onPressed: onAddTask,
                  child: const Text('Add'),
                ),
              ],
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                IconButton(
                  onPressed: onToggle,
                  tooltip: 'Complete ${nextTask!.title}',
                  icon: const Icon(
                    Icons.radio_button_unchecked_rounded,
                    size: 20,
                    color: MarginColors.textMuted,
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        nextTask!.title,
                        style: MarginTypography.bodyMedium.copyWith(
                          color: MarginColors.textPrimary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      if (nextTask!.dueDate != null) ...[
                        const SizedBox(height: 3),
                        Text(
                          'Due ${marginRelativeDate(nextTask!.dueDate!)}',
                          style: MarginTypography.micro,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          if (milestone.trim().isNotEmpty) ...[
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.flag_outlined,
                  size: 14,
                  color: MarginColors.lavenderMuted,
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    milestone,
                    style: MarginTypography.bodySmall,
                  ),
                ),
              ],
            ),
          ],
          if (dueDate != null) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(
                  Icons.event_outlined,
                  size: 14,
                  color: MarginColors.textFaint,
                ),
                const SizedBox(width: 6),
                Text(
                  'Project target ${marginRelativeDate(dueDate!)}',
                  style: MarginTypography.micro,
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _InlineEmpty extends StatelessWidget {
  final IconData icon;
  final String text;
  final String actionLabel;
  final VoidCallback onAction;

  const _InlineEmpty({
    required this.icon,
    required this.text,
    required this.actionLabel,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: MarginColors.surfaceInset,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: MarginColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: MarginColors.textMuted),
          const SizedBox(height: 8),
          Text(text, style: MarginTypography.bodySmall),
          const SizedBox(height: 8),
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(padding: EdgeInsets.zero),
            child: Text(actionLabel),
          ),
        ],
      ),
    );
  }
}
