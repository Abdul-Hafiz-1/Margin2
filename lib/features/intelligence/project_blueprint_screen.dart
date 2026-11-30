import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../../core/models/models.dart';
import '../../core/services/state_service.dart';
import '../../core/services/workspace_service.dart';
import '../../shared/components/margin_ui.dart';
import '../../theme/colors.dart';
import '../../theme/typography.dart';

/// A blueprint is a proposal, not a command. Each section can be edited and
/// approved independently, and the screen states exactly what approval does.
class ProjectBlueprintScreen extends StatefulWidget {
  final JournalEntry entry;
  final AnalysisResult? analysis;
  final Project? linkedProject;

  const ProjectBlueprintScreen({
    super.key,
    required this.entry,
    this.analysis,
    this.linkedProject,
  });

  @override
  State<ProjectBlueprintScreen> createState() => _ProjectBlueprintScreenState();
}

class _BlueprintTaskDraft {
  final String id;
  String title;
  bool selected;

  _BlueprintTaskDraft({
    required this.id,
    required this.title,
    required this.selected,
  });

  AnalysisProposal toProposal() => AnalysisProposal(
    id: id,
    type: ProposalType.task,
    title: title.trim(),
    isSelected: selected,
  );
}

class _ProjectBlueprintScreenState extends State<ProjectBlueprintScreen> {
  static const _uuid = Uuid();

  late final TextEditingController _objective;
  late final TextEditingController _scope;
  late final TextEditingController _exclusions;
  late final TextEditingController _milestones;
  late final TextEditingController _risks;
  late final TextEditingController _assumptions;
  late final TextEditingController _resources;
  late final TextEditingController _decisions;
  late final TextEditingController _openQuestions;
  final TextEditingController _projectName = TextEditingController();

  late List<_BlueprintTaskDraft> _tasks;

  final Map<String, bool> _approved = {
    'objective': true,
    'scope': false,
    'exclusions': false,
    'milestones': true,
    'tasks': true,
    'risks': false,
    'assumptions': false,
    'resources': false,
    'decisions': true,
    'openQuestions': false,
  };

  bool _isSaving = false;
  String? _errorMessage;
  bool _createProject = false;

  @override
  void initState() {
    super.initState();
    final a = widget.analysis;
    final p = widget.linkedProject;
    final latest = p == null
        ? null
        : StateService.instance.blueprints
              .where((b) => b.projectId == p.id)
              .firstOrNull;

    _objective = TextEditingController(
      text: p?.description ?? a?.summary ?? widget.entry.content.trim(),
    );
    _scope = TextEditingController(
      text: latest?.scopeAndExclusions.join('\n') ?? '',
    );
    _exclusions = TextEditingController(
      text: latest?.exclusions.join('\n') ?? '',
    );
    _milestones = TextEditingController(
      text:
          (latest?.milestones.isNotEmpty == true
                  ? latest!.milestones
                  : (a?.milestones ?? const []))
              .join('\n'),
    );
    _risks = TextEditingController(
      text:
          (latest?.risks.isNotEmpty == true
                  ? latest!.risks
                  : (a?.risks ?? const []))
              .join('\n'),
    );
    _assumptions = TextEditingController(
      text:
          (latest?.assumptions.isNotEmpty == true
                  ? latest!.assumptions
                  : (a?.assumptions ?? const []))
              .join('\n'),
    );
    _resources = TextEditingController(
      text: latest?.resources.join('\n') ?? '',
    );
    _decisions = TextEditingController(
      text:
          (latest?.decisions.isNotEmpty == true
                  ? latest!.decisions
                  : (p?.decisions ?? const []))
              .join('\n'),
    );
    _openQuestions = TextEditingController(
      text:
          (latest?.openQuestions.isNotEmpty == true
                  ? latest!.openQuestions
                  : (a?.clarifyingQuestions ?? const []))
              .join('\n'),
    );
    _projectName.text =
        p?.name ??
        (a?.possibleProjects.isNotEmpty == true
            ? a!.possibleProjects.first.title
            : a?.titleSuggestion ?? widget.entry.title);

    final taskSource = latest != null && latest.proposedTasks.isNotEmpty
        ? latest.proposedTasks
        : (a?.suggestedTasks ?? const <AnalysisProposal>[])
              .where((t) => t.type != ProposalType.decision)
              .toList();
    _tasks = taskSource
        .map(
          (t) => _BlueprintTaskDraft(
            id: t.id,
            title: t.title,
            selected: t.isSelected,
          ),
        )
        .toList();

    _approved['tasks'] = _tasks.isNotEmpty;
  }

  @override
  void dispose() {
    for (final controller in [
      _objective,
      _scope,
      _exclusions,
      _milestones,
      _risks,
      _assumptions,
      _resources,
      _decisions,
      _openQuestions,
      _projectName,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  List<String> _split(TextEditingController controller) => controller.text
      .split('\n')
      .map((line) => line.trim())
      .where((line) => line.isNotEmpty)
      .toList();

  Project? get _project =>
      widget.linkedProject ??
      StateService.instance.projects
          .where((p) => p.id == widget.entry.linkedProjectId)
          .firstOrNull;

  Future<void> _save() async {
    final approvedKeys = _approved.entries
        .where((e) => e.value)
        .map((e) => e.key)
        .toList();
    if (approvedKeys.isEmpty) {
      setState(
        () => _errorMessage =
            'Approve at least one section, or nothing will be applied.',
      );
      return;
    }
    if (_objective.text.trim().isEmpty) {
      setState(() => _errorMessage = 'The objective cannot be empty.');
      return;
    }

    final existingProject = _project;
    final needsProject = existingProject == null && _createProject;
    if (needsProject && _projectName.text.trim().isEmpty) {
      setState(() => _errorMessage = 'Give the new project a name.');
      return;
    }

    final preview = <String>[
      if (existingProject != null) ...[
        if (_approved['objective'] == true) 'Replace the project objective',
        if (_approved['milestones'] == true) 'Set the next milestone',
        if (_approved['decisions'] == true && _split(_decisions).isNotEmpty)
          'Record ${_split(_decisions).length} decisions',
        if (_approved['tasks'] == true)
          'Create ${_tasks.where((t) => t.selected).length} tasks',
      ],
      if (needsProject) 'Create project “${_projectName.text.trim()}”',
      if (existingProject == null && !needsProject)
        'Save this as a blueprint revision, not yet linked to a project',
      'Keep every section in an immutable revision',
    ];

    final confirmed = await _confirm(context, preview);
    if (confirmed != true || !mounted) return;

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      var project = existingProject;
      if (needsProject && widget.analysis != null) {
        project = await StateService.instance.applyAnalysisSelection(
          entry: widget.entry,
          analysis: widget.analysis!,
          projectName: _projectName.text.trim(),
          projectDescription: _objective.text.trim(),
          selectedTasks: const [],
          approvedDecisions: const [],
          workspaceId: widget.entry.workspaceId,
        );
      }

      final now = DateTime.now();
      final draft = Blueprint(
        id: 'bp_${_uuid.v4()}',
        projectId: project?.id,
        sourceJournalId: widget.entry.id,
        sourceAnalysisId: widget.analysis?.id ?? widget.entry.latestAnalysisId,
        createdAt: now,
        updatedAt: now,
        objective: _objective.text.trim(),
        scopeAndExclusions: _split(_scope),
        exclusions: _split(_exclusions),
        milestones: _split(_milestones),
        proposedTasks: _tasks.map((t) => t.toProposal()).toList(),
        risks: _split(_risks),
        assumptions: _split(_assumptions),
        resources: _split(_resources),
        decisions: _split(_decisions),
        openQuestions: _split(_openQuestions),
        approvedSections: Map<String, bool>.from(_approved),
      );

      final saved = await StateService.instance.approveBlueprintRevision(
        draftBlueprint: draft,
        entry: widget.entry,
        linkedProject: project,
      );

      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            project == null
                ? 'Blueprint v${saved.version} saved. No project is linked yet.'
                : 'Blueprint v${saved.version} saved and approved sections applied.',
          ),
        ),
      );
      Navigator.pop(context, saved);
    } on PermissionDeniedException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _errorMessage = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _errorMessage = 'Nothing was saved. $e';
      });
    }
  }

  Future<bool?> _confirm(BuildContext context, List<String> preview) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Save this revision?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Only the sections you approved will change anything.',
              style: MarginTypography.bodySmall,
            ),
            const SizedBox(height: 12),
            ...preview.map(
              (line) => Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.arrow_right_rounded,
                      size: 17,
                      color: MarginColors.lavender,
                    ),
                    Expanded(
                      child: Text(line, style: MarginTypography.bodySmall),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep editing'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Save revision'),
          ),
        ],
      ),
    );
  }

  void _toggleAll(bool value) {
    setState(() {
      for (final key in _approved.keys) {
        _approved[key] = value;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final project = _project;
    final allApproved = _approved.values.every((v) => v);
    final approvedCount = _approved.values.where((v) => v).length;

    return Scaffold(
      backgroundColor: MarginColors.canvas,
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Close blueprint',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Text('Blueprint', style: MarginTypography.headingSmall),
        actions: [
          TextButton(
            onPressed: () => _toggleAll(!allApproved),
            child: Text(allApproved ? 'Clear approval' : 'Approve all'),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          project == null
                              ? 'A blueprint for this thought'
                              : 'Revision for ${project.name}',
                          style: MarginTypography.displaySmall,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          project == null
                              ? 'This thought has no project yet. You can still save a blueprint revision, and create a project from it.'
                              : 'Edit anything. Approve only the sections you want applied.',
                          style: MarginTypography.bodySmall,
                        ),
                        const SizedBox(height: 18),
                        if (_errorMessage != null) ...[
                          MarginNotice(
                            message: _errorMessage!,
                            tone: MarginNoticeTone.error,
                            dismissible: true,
                            onDismiss: () =>
                                setState(() => _errorMessage = null),
                          ),
                          const SizedBox(height: 14),
                        ],
                        _Section(
                          title: 'Objective',
                          helper: 'What this work is for. Replaces the project objective when approved.',
                          approved: _approved['objective'] ?? false,
                          onApproved: (value) =>
                              setState(() => _approved['objective'] = value),
                          child: TextField(
                            controller: _objective,
                            minLines: 3,
                            maxLines: 6,
                            decoration: const InputDecoration(
                              hintText: 'What does done look like?',
                            ),
                          ),
                        ),
                        _Section(
                          title: 'Scope',
                          helper: 'Saved in the revision. One item per line.',
                          approved: _approved['scope'] ?? false,
                          onApproved: (value) =>
                              setState(() => _approved['scope'] = value),
                          child: _LinesField(
                            controller: _scope,
                            hint: 'What is included?',
                          ),
                        ),
                        _Section(
                          title: 'Exclusions',
                          helper: 'What this deliberately does not cover.',
                          approved: _approved['exclusions'] ?? false,
                          onApproved: (value) =>
                              setState(() => _approved['exclusions'] = value),
                          child: _LinesField(
                            controller: _exclusions,
                            hint: 'What is out of scope?',
                          ),
                        ),
                        _Section(
                          title: 'Milestones',
                          helper: 'The first approved milestone becomes the project’s next milestone.',
                          approved: _approved['milestones'] ?? false,
                          onApproved: (value) =>
                              setState(() => _approved['milestones'] = value),
                          child: _LinesField(
                            controller: _milestones,
                            hint: 'One milestone per line',
                          ),
                        ),
                        _Section(
                          title: 'Tasks',
                          helper: 'Only checked tasks are created, and only when you approve this section.',
                          approved: _approved['tasks'] ?? false,
                          onApproved: (value) =>
                              setState(() => _approved['tasks'] = value),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (_tasks.isEmpty)
                                Text(
                                  'No task suggestions. Add one if the work needs a concrete step.',
                                  style: MarginTypography.bodySmall,
                                )
                              else
                                ..._tasks.map(
                                  (task) => CheckboxListTile(
                                    value: task.selected,
                                    onChanged: (value) => setState(
                                      () => task.selected = value ?? false,
                                    ),
                                    controlAffinity:
                                        ListTileControlAffinity.leading,
                                    contentPadding: EdgeInsets.zero,
                                    dense: true,
                                    title: TextFormField(
                                      initialValue: task.title,
                                      onChanged: (value) => task.title = value,
                                      style: MarginTypography.bodySmall
                                          .copyWith(
                                            color: MarginColors.textPrimary,
                                          ),
                                      decoration: const InputDecoration(
                                        isDense: true,
                                        border: InputBorder.none,
                                        hintText: 'Task',
                                      ),
                                    ),
                                  ),
                                ),
                              TextButton.icon(
                                onPressed: () => setState(() {
                                  _tasks.add(
                                    _BlueprintTaskDraft(
                                      id: 'bp_task_${DateTime.now().microsecondsSinceEpoch}',
                                      title: '',
                                      selected: true,
                                    ),
                                  );
                                }),
                                icon: const Icon(Icons.add_rounded, size: 16),
                                label: const Text('Add a task'),
                              ),
                            ],
                          ),
                        ),
                        _Section(
                          title: 'Risks',
                          helper: 'Saved in the revision.',
                          approved: _approved['risks'] ?? false,
                          onApproved: (value) =>
                              setState(() => _approved['risks'] = value),
                          child: _LinesField(
                            controller: _risks,
                            hint: 'What could go wrong?',
                          ),
                        ),
                        _Section(
                          title: 'Assumptions',
                          helper: 'What must be true for this plan to work?',
                          approved: _approved['assumptions'] ?? false,
                          onApproved: (value) =>
                              setState(() => _approved['assumptions'] = value),
                          child: _LinesField(
                            controller: _assumptions,
                            hint: 'One assumption per line',
                          ),
                        ),
                        _Section(
                          title: 'Resources',
                          helper: 'Time, people, tools or money needed.',
                          approved: _approved['resources'] ?? false,
                          onApproved: (value) =>
                              setState(() => _approved['resources'] = value),
                          child: _LinesField(
                            controller: _resources,
                            hint: 'One resource per line',
                          ),
                        ),
                        _Section(
                          title: 'Decisions',
                          helper: 'Approved decisions are recorded against the project.',
                          approved: _approved['decisions'] ?? false,
                          onApproved: (value) =>
                              setState(() => _approved['decisions'] = value),
                          child: _LinesField(
                            controller: _decisions,
                            hint: 'One decision per line',
                          ),
                        ),
                        _Section(
                          title: 'Open questions',
                          helper:
                              'Unresolved questions, kept with the revision.',
                          approved: _approved['openQuestions'] ?? false,
                          onApproved: (value) => setState(
                            () => _approved['openQuestions'] = value,
                          ),
                          child: _LinesField(
                            controller: _openQuestions,
                            hint: 'One question per line',
                          ),
                        ),
                        if (project == null) ...[
                          const SizedBox(height: 8),
                          MarginCard(
                            color: MarginColors.surfaceInset,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SwitchListTile.adaptive(
                                  value: _createProject,
                                  onChanged: (value) =>
                                      setState(() => _createProject = value),
                                  contentPadding: EdgeInsets.zero,
                                  title: Text(
                                    'Create a project from this blueprint',
                                    style: MarginTypography.bodyMedium.copyWith(
                                      color: MarginColors.textPrimary,
                                    ),
                                  ),
                                  subtitle: Text(
                                    widget.analysis == null
                                        ? 'Needs a completed AI review to create a project from here.'
                                        : 'A project is created with this objective before the revision is applied.',
                                    style: MarginTypography.micro,
                                  ),
                                ),
                                if (_createProject) ...[
                                  const SizedBox(height: 10),
                                  TextField(
                                    controller: _projectName,
                                    decoration: const InputDecoration(
                                      labelText: 'Project name',
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              decoration: const BoxDecoration(
                color: MarginColors.canvasRaised,
                border: Border(
                  top: BorderSide(color: MarginColors.borderSubtle),
                ),
              ),
              child: SafeArea(
                top: false,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '$approvedCount of ${_approved.length} sections approved',
                            style: MarginTypography.micro,
                          ),
                        ),
                        const SizedBox(width: 10),
                        FilledButton.icon(
                          onPressed: _isSaving ? null : _save,
                          icon: const Icon(Icons.save_outlined, size: 17),
                          label: Text(_isSaving ? 'Saving…' : 'Save revision'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final String helper;
  final bool approved;
  final ValueChanged<bool> onApproved;
  final Widget child;

  const _Section({
    required this.title,
    required this.helper,
    required this.approved,
    required this.onApproved,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
      decoration: BoxDecoration(
        color: approved ? MarginColors.surface : MarginColors.surfaceInset,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: approved
              ? MarginColors.borderLight
              : MarginColors.borderSubtle,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(title, style: MarginTypography.headingSmall),
              ),
              Semantics(
                label: 'Apply $title when saving',
                child: Switch.adaptive(value: approved, onChanged: onApproved),
              ),
            ],
          ),
          Text(helper, style: MarginTypography.micro),
          const SizedBox(height: 10),
          Opacity(opacity: approved ? 1 : 0.78, child: child),
        ],
      ),
    );
  }
}

class _LinesField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;

  const _LinesField({required this.controller, required this.hint});

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      minLines: 2,
      maxLines: 8,
      keyboardType: TextInputType.multiline,
      decoration: InputDecoration(hintText: hint),
    );
  }
}
