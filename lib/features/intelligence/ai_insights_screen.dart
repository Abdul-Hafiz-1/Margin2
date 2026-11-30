import 'package:flutter/material.dart';

import '../../core/models/models.dart';
import '../../core/config/firebase_runtime_config.dart';
import '../../core/services/inference_service.dart';
import '../../core/services/state_service.dart';
import '../../core/services/workspace_service.dart';
import '../../shared/components/margin_ui.dart';
import '../../theme/colors.dart';
import '../../theme/typography.dart';

/// A review, not a result screen.
///
/// The person's thought stays the primary object. Every suggestion is a
/// proposal they can edit, keep or discard. Nothing is written until they
/// apply a selection, and the confirmation lists exactly what was created.
class AIInsightsScreen extends StatefulWidget {
  final JournalEntry entry;
  final AnalysisResult analysis;
  final VoidCallback onOpenBlueprint;
  final ValueChanged<Project> onProjectCreated;
  final VoidCallback? onSavedInsight;

  const AIInsightsScreen({
    super.key,
    required this.entry,
    required this.analysis,
    required this.onOpenBlueprint,
    required this.onProjectCreated,
    this.onSavedInsight,
  });

  @override
  State<AIInsightsScreen> createState() => _AIInsightsScreenState();
}

class _TaskDraft {
  final String id;
  String title;
  String description;
  TaskPriority priority;
  bool selected;
  DateTime? dueDate;

  _TaskDraft({
    required this.id,
    required this.title,
    required this.description,
    required this.priority,
    required this.selected,
    this.dueDate,
  });

  AnalysisProposal toProposal() => AnalysisProposal(
    id: id,
    type: ProposalType.task,
    title: title.trim(),
    description: description.trim(),
    priority: priority,
    isSelected: selected,
    dueDate: dueDate,
  );
}

class _DecisionDraft {
  final String id;
  String text;
  bool selected;

  _DecisionDraft({
    required this.id,
    required this.text,
    required this.selected,
  });
}

class _AIInsightsScreenState extends State<AIInsightsScreen> {
  final TextEditingController _projectTitleController = TextEditingController();
  final TextEditingController _projectDescriptionController =
      TextEditingController();
  final TextEditingController _researchController = TextEditingController();

  late List<_TaskDraft> _tasks;
  late List<_DecisionDraft> _decisions;
  bool _createProject = false;
  String? _existingProjectId;
  String _projectCategory = 'General';
  String? _destinationWorkspaceId;
  bool _isApplying = false;
  String? _errorMessage;
  bool _researchBusy = false;
  String? _researchAnswer;
  String? _researchError;

  @override
  void initState() {
    super.initState();
    _tasks = widget.analysis.suggestedTasks
        .where((p) => p.type != ProposalType.decision)
        .map(
          (p) => _TaskDraft(
            id: p.id,
            title: p.title,
            description: p.description,
            priority: p.priority,
            selected: p.isSelected,
            dueDate: p.dueDate,
          ),
        )
        .toList();

    final decisionProposals = widget.analysis.suggestedTasks
        .where((p) => p.type == ProposalType.decision)
        .map((p) => _DecisionDraft(id: p.id, text: p.title, selected: true))
        .toList();
    _decisions = decisionProposals;

    final linked = StateService.instance.projects
        .where((p) => p.id == widget.entry.linkedProjectId)
        .firstOrNull;
    _existingProjectId = linked?.id;
    _createProject = false;
    _projectTitleController.text =
        linked?.name ??
        (widget.analysis.possibleProjects.isNotEmpty
            ? widget.analysis.possibleProjects.first.title
            : widget.analysis.titleSuggestion);
    _projectDescriptionController.text =
        linked?.description ?? widget.analysis.proposedNextAction;
    _projectCategory =
        linked?.category ??
        (widget.analysis.tags.isNotEmpty
            ? widget.analysis.tags.first
            : 'General');
    _destinationWorkspaceId =
        widget.entry.workspaceId ??
        WorkspaceService.instance.activeWorkspace?.id;
    _researchController.text = _defaultResearchQuestion();
  }

  String _defaultResearchQuestion() {
    if (widget.analysis.clarifyingQuestions.isNotEmpty) {
      return widget.analysis.clarifyingQuestions.first;
    }
    if (widget.analysis.proposedNextAction.trim().isNotEmpty) {
      return 'What is the best way to ${widget.analysis.proposedNextAction.trim().toLowerCase()}?';
    }
    return 'What should I know before acting on this?';
  }

  @override
  void dispose() {
    _projectTitleController.dispose();
    _projectDescriptionController.dispose();
    _researchController.dispose();
    super.dispose();
  }

  int get _selectedTaskCount => _tasks.where((t) => t.selected).length;
  int get _selectedDecisionCount => _decisions.where((d) => d.selected).length;

  bool get _canApply =>
      !_isApplying &&
      (_selectedTaskCount > 0 ||
          _selectedDecisionCount > 0 ||
          (_createProject && _projectTitleController.text.trim().isNotEmpty));

  Future<void> _apply({required bool insightOnly}) async {
    if (!_canApply && !insightOnly) return;
    if (!insightOnly &&
        _createProject &&
        _projectTitleController.text.trim().isEmpty) {
      setState(
        () => _errorMessage = 'Give the project a name, or turn it off.',
      );
      return;
    }

    setState(() {
      _isApplying = true;
      _errorMessage = null;
    });

    try {
      final project = await StateService.instance.applyAnalysisSelection(
        entry: widget.entry,
        analysis: widget.analysis,
        projectName: insightOnly || !_createProject
            ? null
            : _projectTitleController.text.trim(),
        projectCategory: _projectCategory,
        projectDescription: _projectDescriptionController.text.trim(),
        priority: _tasks.any((t) => t.priority == TaskPriority.high)
            ? TaskPriority.high
            : TaskPriority.medium,
        selectedTasks: insightOnly
            ? const []
            : _tasks.map((t) => t.toProposal()).toList(),
        approvedDecisions: insightOnly
            ? const []
            : _decisions
                  .where((d) => d.selected)
                  .map((d) => d.text.trim())
                  .where((t) => t.isNotEmpty)
                  .toList(),
        existingProject: _existingProjectId == null
            ? null
            : StateService.instance.projects
                  .where((p) => p.id == _existingProjectId)
                  .firstOrNull,
        workspaceId: _destinationWorkspaceId,
      );

      if (!mounted) return;
      setState(() => _isApplying = false);

      final created = <String>[
        if (project != null)
          _existingProjectId == null
              ? 'Project “${project.name}”'
              : 'Updated project “${project.name}”',
        if (!insightOnly && _selectedTaskCount > 0)
          '$_selectedTaskCount ${_selectedTaskCount == 1 ? 'task' : 'tasks'}',
        if (!insightOnly && _selectedDecisionCount > 0)
          '$_selectedDecisionCount ${_selectedDecisionCount == 1 ? 'decision' : 'decisions'}',
      ];

      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Saved'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                created.isEmpty
                    ? 'The review was marked as saved. No new items were created.'
                    : 'Created on this device:',
                style: MarginTypography.bodySmall,
              ),
              if (created.isNotEmpty) ...[
                const SizedBox(height: 10),
                ...created.map(
                  (line) => Padding(
                    padding: const EdgeInsets.only(bottom: 5),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.check_rounded,
                          size: 15,
                          color: MarginColors.mint,
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            line,
                            style: MarginTypography.bodySmall.copyWith(
                              color: MarginColors.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'They are stored encrypted on this device. Cloud sync is separate and only runs when configured.',
                  style: MarginTypography.micro,
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Stay here'),
            ),
            if (project != null)
              FilledButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  widget.onProjectCreated(project);
                },
                child: const Text('Open project'),
              )
            else
              FilledButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  if (widget.onSavedInsight != null) {
                    widget.onSavedInsight!();
                  } else {
                    Navigator.maybePop(context);
                  }
                },
                child: const Text('Done'),
              ),
          ],
        ),
      );
    } on PermissionDeniedException catch (e) {
      if (!mounted) return;
      setState(() {
        _isApplying = false;
        _errorMessage = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isApplying = false;
        _errorMessage = 'Nothing was saved. $e';
      });
    }
  }

  Future<void> _askResearchQuestion() async {
    final question = _researchController.text.trim();
    if (question.isEmpty) return;

    final inference = InferenceService.instance;
    if (!inference.cloudConfigured) {
      setState(() {
        _researchError = 'AI is not configured in this build, so no answer can be generated. Nothing was sent.';
        _researchAnswer = null;
      });
      return;
    }
    if (!inference.hasCloudConsent) {
      setState(() {
        _researchError = 'This needs cloud AI, and cloud consent is off. Turn it on in Settings if you want to send this question.';
        _researchAnswer = null;
      });
      return;
    }

    setState(() {
      _researchBusy = true;
      _researchError = null;
      _researchAnswer = null;
    });

    try {
      final answer = await inference.askFollowUp(widget.entry, question);
      if (!mounted) return;
      setState(() {
        _researchBusy = false;
        _researchAnswer = answer;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _researchBusy = false;
        _researchError = 'The question could not be answered. $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MarginColors.canvas,
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Close review',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Text('Review', style: MarginTypography.headingSmall),
        actions: [
          TextButton.icon(
            onPressed: widget.onOpenBlueprint,
            icon: const Icon(Icons.account_tree_outlined, size: 16),
            label: const Text('Blueprint'),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 1000;
            if (wide) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 380,
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(24, 16, 12, 48),
                      child: _SourcePane(
                        entry: widget.entry,
                        analysis: widget.analysis,
                        onOpenBlueprint: widget.onOpenBlueprint,
                      ),
                    ),
                  ),
                  const VerticalDivider(
                    width: 1,
                    thickness: 1,
                    color: MarginColors.borderSubtle,
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        Expanded(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 720),
                              child: _reviewBody(context),
                            ),
                          ),
                        ),
                        _ApplyBar(
                          applying: _isApplying,
                          canApply: _canApply,
                          selectedTasks: _selectedTaskCount,
                          selectedDecisions: _selectedDecisionCount,
                          projectEnabled: _createProject,
                          onApply: () => _apply(insightOnly: false),
                          onInsightOnly: () => _apply(insightOnly: true),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            }

            return Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 720),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _SourcePane(
                              entry: widget.entry,
                              analysis: widget.analysis,
                              onOpenBlueprint: widget.onOpenBlueprint,
                              compact: true,
                            ),
                            const SizedBox(height: 20),
                            _reviewBody(context),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                _ApplyBar(
                  applying: _isApplying,
                  canApply: _canApply,
                  selectedTasks: _selectedTaskCount,
                  selectedDecisions: _selectedDecisionCount,
                  projectEnabled: _createProject,
                  onApply: () => _apply(insightOnly: false),
                  onInsightOnly: () => _apply(insightOnly: true),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _reviewBody(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_errorMessage != null) ...[
          MarginNotice(
            message: _errorMessage!,
            tone: MarginNoticeTone.error,
            dismissible: true,
            onDismiss: () => setState(() => _errorMessage = null),
          ),
          const SizedBox(height: 16),
        ],
        const _SectionTitle(
          title: 'Summary',
          helper: 'Written from your thought. Edit anything before saving.',
        ),
        const SizedBox(height: 8),
        MarginCard(
          child: Text(
            widget.analysis.summary.trim().isEmpty
                ? 'The review did not produce a summary.'
                : widget.analysis.summary,
            style: MarginTypography.bodyMedium.copyWith(
              color: MarginColors.textPrimary,
              height: 1.65,
            ),
          ),
        ),
        if (widget.analysis.keyPoints.isNotEmpty) ...[
          const SizedBox(height: 24),
          const _SectionTitle(title: 'Observations'),
          const SizedBox(height: 6),
          ...widget.analysis.keyPoints.map(
            (point) => Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 7),
                    child: Container(
                      width: 4,
                      height: 4,
                      decoration: const BoxDecoration(
                        color: MarginColors.textFaint,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      point,
                      style: MarginTypography.bodySmall.copyWith(
                        color: MarginColors.textPrimary,
                        height: 1.55,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 26),
        _SectionTitle(
          title: 'Tasks',
          helper: _tasks.isEmpty
              ? 'No task suggestions for this thought.'
              : '$_selectedTaskCount of ${_tasks.length} kept',
          trailing: _tasks.isEmpty
              ? null
              : TextButton(
                  onPressed: () => setState(() {
                    final allOn = _tasks.every((t) => t.selected);
                    for (final t in _tasks) {
                      t.selected = !allOn;
                    }
                  }),
                  child: Text(
                    _tasks.every((t) => t.selected)
                        ? 'Deselect all'
                        : 'Select all',
                  ),
                ),
        ),
        if (_tasks.isEmpty)
          Text(
            'You can still save the review, or create tasks later from the thought.',
            style: MarginTypography.bodySmall,
          )
        else
          ..._tasks.map(
            (task) => _TaskDraftTile(
              key: ValueKey(task.id),
              draft: task,
              onChanged: () => setState(() {}),
              onRemove: () => setState(() => _tasks.remove(task)),
            ),
          ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => setState(() {
              _tasks.add(
                _TaskDraft(
                  id: 'manual_${DateTime.now().microsecondsSinceEpoch}',
                  title: '',
                  description: '',
                  priority: TaskPriority.medium,
                  selected: true,
                ),
              );
            }),
            icon: const Icon(Icons.add_rounded, size: 17),
            label: const Text('Add a task'),
          ),
        ),
        const SizedBox(height: 22),
        _SectionTitle(
          title: 'Decisions',
          helper: _decisions.isEmpty
              ? 'No decisions were detected.'
              : '$_selectedDecisionCount of ${_decisions.length} kept',
        ),
        if (_decisions.isEmpty)
          Text(
            'A decision is a choice you have already made. Add one only if the thought contains it.',
            style: MarginTypography.bodySmall,
          )
        else
          ..._decisions.map(
            (decision) => CheckboxListTile(
              value: decision.selected,
              onChanged: (value) =>
                  setState(() => decision.selected = value ?? false),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: TextFormField(
                initialValue: decision.text,
                onChanged: (value) => decision.text = value,
                style: MarginTypography.bodySmall.copyWith(
                  color: MarginColors.textPrimary,
                ),
                decoration: const InputDecoration(
                  isDense: true,
                  border: InputBorder.none,
                  hintText: 'Decision',
                ),
              ),
            ),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => setState(() {
              _decisions.add(
                _DecisionDraft(
                  id: 'dec_manual_${DateTime.now().microsecondsSinceEpoch}',
                  text: '',
                  selected: true,
                ),
              );
            }),
            icon: const Icon(Icons.add_rounded, size: 17),
            label: const Text('Add a decision'),
          ),
        ),
        const SizedBox(height: 26),
        _SectionTitle(
          title: 'Project',
          helper: 'Optional. Tasks can be created without one.',
        ),
        const SizedBox(height: 4),
        SwitchListTile.adaptive(
          value: _createProject,
          onChanged: (value) => setState(() => _createProject = value),
          contentPadding: EdgeInsets.zero,
          title: Text(
            _existingProjectId != null
                ? 'Add to the linked project'
                : 'Create a project from this thought',
            style: MarginTypography.bodyMedium.copyWith(
              color: MarginColors.textPrimary,
            ),
          ),
          subtitle: Text(
            _existingProjectId != null
                ? 'Tasks and decisions will join the existing project.'
                : 'A project is a container for work, not a label on the thought.',
            style: MarginTypography.micro,
          ),
        ),
        if (_createProject && _existingProjectId == null) ...[
          const SizedBox(height: 12),
          TextField(
            controller: _projectTitleController,
            onChanged: (_) => setState(() {}),
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'Project name',
              hintText: 'Name it the way you would say it',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _projectDescriptionController,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(
              labelText: 'Objective (optional)',
              hintText: 'What does done look like?',
            ),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: _projectCategory,
            decoration: const InputDecoration(labelText: 'Category'),
            dropdownColor: MarginColors.surfaceHigh,
            items:
                const [
                      'General',
                      'Creative',
                      'Work',
                      'Health',
                      'Learning',
                      'Personal',
                    ]
                    .map(
                      (value) =>
                          DropdownMenuItem(value: value, child: Text(value)),
                    )
                    .toList(),
            onChanged: (value) =>
                setState(() => _projectCategory = value ?? 'General'),
          ),
        ],
        const SizedBox(height: 24),
        _SectionTitle(
          title: 'Where this is saved',
          helper: 'Your thought stays where it is.',
        ),
        const SizedBox(height: 8),
        _DestinationPicker(
          destinationId: _destinationWorkspaceId,
          onChanged: (id) => setState(() => _destinationWorkspaceId = id),
        ),
        if (widget.analysis.clarifyingQuestions.isNotEmpty ||
            widget.analysis.assumptions.isNotEmpty ||
            widget.analysis.risks.isNotEmpty) ...[
          const SizedBox(height: 22),
          _Disclosure(
            title: 'Questions, assumptions and risks',
            count:
                widget.analysis.clarifyingQuestions.length +
                widget.analysis.assumptions.length +
                widget.analysis.risks.length,
            children: [
              if (widget.analysis.clarifyingQuestions.isNotEmpty)
                _BulletGroup(
                  title: 'Open questions',
                  items: widget.analysis.clarifyingQuestions,
                  color: MarginColors.butter,
                  icon: Icons.help_outline_rounded,
                ),
              if (widget.analysis.assumptions.isNotEmpty)
                _BulletGroup(
                  title: 'Assumptions',
                  items: widget.analysis.assumptions,
                  color: MarginColors.sky,
                  icon: Icons.lightbulb_outline_rounded,
                ),
              if (widget.analysis.risks.isNotEmpty)
                _BulletGroup(
                  title: 'Risks',
                  items: widget.analysis.risks,
                  color: MarginColors.peach,
                  icon: Icons.warning_amber_rounded,
                ),
            ],
          ),
        ],
        const SizedBox(height: 10),
        _Disclosure(
          title: 'Explore a question',
          helper: 'Answers come from AI knowledge, not live web research.',
          children: [
            TextField(
              controller: _researchController,
              minLines: 2,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Your question',
                hintText: 'What do you want to understand better?',
              ),
            ),
            const SizedBox(height: 10),
            const MarginNotice(
              message: 'Web research is not connected in this build. If you continue, the question is sent to cloud AI and the answer is generated from model knowledge — no live sources are retrieved, so treat it as a starting point, not verified fact.',
              tone: MarginNoticeTone.warning,
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                FilledButton.tonalIcon(
                  onPressed: _researchBusy ? null : _askResearchQuestion,
                  icon: _researchBusy
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.travel_explore_rounded, size: 17),
                  label: Text(_researchBusy ? 'Asking…' : 'Ask cloud AI'),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Consent: ${InferenceService.instance.hasCloudConsent ? 'cloud AI allowed' : 'cloud AI off'}',
                    style: MarginTypography.micro,
                  ),
                ),
              ],
            ),
            if (_researchError != null) ...[
              const SizedBox(height: 12),
              MarginNotice(
                message: _researchError!,
                tone: MarginNoticeTone.error,
              ),
            ],
            if (_researchAnswer != null) ...[
              const SizedBox(height: 12),
              MarginCard(
                color: MarginColors.surfaceInset,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.cloud_outlined,
                          size: 15,
                          color: MarginColors.sky,
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            'Model answer · no sources retrieved',
                            style: MarginTypography.micro.copyWith(
                              color: MarginColors.sky,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SelectableText(
                      _researchAnswer!,
                      style: MarginTypography.bodySmall.copyWith(
                        color: MarginColors.textPrimary,
                        height: 1.6,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 18),
        _ProvenancePanel(analysis: widget.analysis),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;
  final String? helper;
  final Widget? trailing;

  const _SectionTitle({required this.title, this.helper, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(title, style: MarginTypography.headingSmall),
              ),
              if (helper != null) ...[
                const SizedBox(height: 2),
                Text(helper!, style: MarginTypography.micro),
              ],
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }
}

class _SourcePane extends StatelessWidget {
  final JournalEntry entry;
  final AnalysisResult analysis;
  final VoidCallback onOpenBlueprint;
  final bool compact;

  const _SourcePane({
    required this.entry,
    required this.analysis,
    required this.onOpenBlueprint,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('From your thought', style: MarginTypography.overline),
        const SizedBox(height: 8),
        Text(
          entry.title.isEmpty ? 'Untitled thought' : entry.title,
          style: MarginTypography.headingMedium,
        ),
        const SizedBox(height: 6),
        Text(
          '${marginRelativeDate(entry.createdAt)} · ${marginClock(entry.createdAt)}',
          style: MarginTypography.micro,
        ),
        const SizedBox(height: 14),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: MarginColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: MarginColors.border),
          ),
          child: Text(
            entry.content.trim().isEmpty
                ? 'This thought has no text. There is nothing for AI to read.'
                : entry.content,
            maxLines: compact ? 8 : null,
            overflow: compact ? TextOverflow.ellipsis : null,
            style: MarginTypography.bodySmall.copyWith(
              color: MarginColors.textPrimary,
              height: 1.65,
            ),
          ),
        ),
        if (compact && entry.content.length > 480)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Original thought'),
                  content: SingleChildScrollView(
                    child: SelectableText(entry.content),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Close'),
                    ),
                  ],
                ),
              ),
              child: const Text('Read the whole thought'),
            ),
          ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: onOpenBlueprint,
          icon: const Icon(Icons.account_tree_outlined, size: 16),
          label: const Text('Build a blueprint'),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 42),
            alignment: Alignment.centerLeft,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'A blueprint turns this into an objective, milestones and risks you approve section by section.',
          style: MarginTypography.micro,
        ),
        if (analysis.detectedGoals.isNotEmpty) ...[
          const SizedBox(height: 22),
          Text('Goals detected', style: MarginTypography.label),
          const SizedBox(height: 6),
          ...analysis.detectedGoals.map(
            (goal) => Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: Row(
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
                      goal,
                      style: MarginTypography.bodySmall.copyWith(
                        color: MarginColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        if (analysis.milestones.isNotEmpty) ...[
          const SizedBox(height: 18),
          Text('Suggested milestones', style: MarginTypography.label),
          const SizedBox(height: 6),
          ...analysis.milestones.map(
            (milestone) => Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: Text(
                '· $milestone',
                style: MarginTypography.bodySmall.copyWith(
                  color: MarginColors.textSecondary,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _TaskDraftTile extends StatefulWidget {
  final _TaskDraft draft;
  final VoidCallback onChanged;
  final VoidCallback onRemove;

  const _TaskDraftTile({
    super.key,
    required this.draft,
    required this.onChanged,
    required this.onRemove,
  });

  @override
  State<_TaskDraftTile> createState() => _TaskDraftTileState();
}

class _TaskDraftTileState extends State<_TaskDraftTile> {
  late final TextEditingController _title = TextEditingController(
    text: widget.draft.title,
  );
  late final TextEditingController _description = TextEditingController(
    text: widget.draft.description,
  );

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final draft = widget.draft;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(6, 8, 8, 10),
      decoration: BoxDecoration(
        color: draft.selected
            ? MarginColors.surface
            : MarginColors.surfaceInset,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: draft.selected
              ? MarginColors.borderLight
              : MarginColors.borderSubtle,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Checkbox(
            value: draft.selected,
            onChanged: (value) {
              draft.selected = value ?? false;
              widget.onChanged();
            },
            semanticLabel: 'Keep task ${draft.title}',
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _title,
                  onChanged: (value) {
                    draft.title = value;
                    widget.onChanged();
                  },
                  style: MarginTypography.bodyMedium.copyWith(
                    color: draft.selected
                        ? MarginColors.textPrimary
                        : MarginColors.textMuted,
                    fontWeight: FontWeight.w500,
                  ),
                  decoration: const InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                    hintText: 'Task title',
                  ),
                ),
                TextField(
                  controller: _description,
                  onChanged: (value) => draft.description = value,
                  style: MarginTypography.micro,
                  maxLines: 2,
                  minLines: 1,
                  decoration: const InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                    hintText: 'Add detail (optional)',
                  ),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    DropdownButtonHideUnderline(
                      child: DropdownButton<TaskPriority>(
                        value: draft.priority,
                        isDense: true,
                        dropdownColor: MarginColors.surfaceHigh,
                        style: MarginTypography.micro.copyWith(
                          color: MarginColors.textSecondary,
                        ),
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
                        onChanged: (value) {
                          if (value == null) return;
                          draft.priority = value;
                          widget.onChanged();
                        },
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () async {
                        final now = DateTime.now();
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: draft.dueDate ?? now,
                          firstDate: now.subtract(const Duration(days: 1)),
                          lastDate: now.add(const Duration(days: 3650)),
                        );
                        if (picked == null) return;
                        draft.dueDate = picked;
                        widget.onChanged();
                      },
                      style: TextButton.styleFrom(
                        minimumSize: const Size(0, 30),
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                      ),
                      icon: const Icon(Icons.schedule_rounded, size: 13),
                      label: Text(
                        draft.dueDate == null
                            ? 'Add due date'
                            : marginRelativeDate(draft.dueDate!),
                        style: MarginTypography.micro,
                      ),
                    ),
                    if (draft.dueDate != null)
                      IconButton(
                        onPressed: () {
                          draft.dueDate = null;
                          widget.onChanged();
                        },
                        tooltip: 'Remove due date',
                        iconSize: 14,
                        visualDensity: VisualDensity.compact,
                        constraints: const BoxConstraints(
                          minWidth: 28,
                          minHeight: 28,
                        ),
                        icon: const Icon(Icons.close_rounded),
                      ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: widget.onRemove,
            tooltip: 'Discard this suggestion',
            iconSize: 16,
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            icon: const Icon(Icons.close_rounded),
          ),
        ],
      ),
    );
  }
}

class _DestinationPicker extends StatelessWidget {
  final String? destinationId;
  final ValueChanged<String?> onChanged;

  const _DestinationPicker({
    required this.destinationId,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: WorkspaceService.instance,
      builder: (context, _) {
        final service = WorkspaceService.instance;
        final workspaces = service.workspaces;
        final current =
            workspaces.where((w) => w.id == destinationId).firstOrNull ??
            service.activeWorkspace;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final workspace in workspaces)
                  ChoiceChip(
                    label: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          workspace.isPersonal
                              ? Icons.lock_outline_rounded
                              : Icons.group_outlined,
                          size: 13,
                          color: workspace.isPersonal
                              ? MarginColors.mint
                              : MarginColors.sky,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          workspace.isPersonal ? 'Personal' : workspace.name,
                        ),
                      ],
                    ),
                    selected: current?.id == workspace.id,
                    onSelected: (_) => onChanged(workspace.id),
                  ),
              ],
            ),
            const SizedBox(height: 7),
            Text(
              current != null && !current.isPersonal
                  ? 'New tasks and projects will be marked for ${current.name}. Sharing only happens through sync, which is ${FirebaseRuntimeConfig.isFirebaseReady ? 'configured' : 'not configured'} in this build.'
                  : 'New items are personal. They stay encrypted on this device.',
              style: MarginTypography.micro.copyWith(
                color: current != null && !current.isPersonal
                    ? MarginColors.sky
                    : MarginColors.textMuted,
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ApplyBar extends StatelessWidget {
  final bool applying;
  final bool canApply;
  final int selectedTasks;
  final int selectedDecisions;
  final bool projectEnabled;
  final VoidCallback onApply;
  final VoidCallback onInsightOnly;

  const _ApplyBar({
    required this.applying,
    required this.canApply,
    required this.selectedTasks,
    required this.selectedDecisions,
    required this.projectEnabled,
    required this.onApply,
    required this.onInsightOnly,
  });

  @override
  Widget build(BuildContext context) {
    final parts = <String>[
      if (projectEnabled) '1 project',
      if (selectedTasks > 0) '$selectedTasks tasks',
      if (selectedDecisions > 0) '$selectedDecisions decisions',
    ];
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      decoration: const BoxDecoration(
        color: MarginColors.canvasRaised,
        border: Border(top: BorderSide(color: MarginColors.borderSubtle)),
      ),
      child: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  parts.isEmpty
                      ? 'Nothing selected yet'
                      : 'Will create ${parts.join(' · ')}',
                  style: MarginTypography.micro,
                  maxLines: 2,
                ),
                const SizedBox(height: 8),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    TextButton(
                      onPressed: applying ? null : onInsightOnly,
                      child: const Text('Save review only'),
                    ),
                    FilledButton(
                      onPressed: applying || !canApply ? null : onApply,
                      child: Text(applying ? 'Saving…' : 'Apply selection'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Disclosure extends StatelessWidget {
  final String title;
  final String? helper;
  final int? count;
  final List<Widget> children;

  const _Disclosure({
    required this.title,
    this.helper,
    this.count,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: 8),
        title: Text(
          count == null ? title : '$title ($count)',
          style: MarginTypography.bodyMedium.copyWith(
            color: MarginColors.textPrimary,
            fontWeight: FontWeight.w500,
          ),
        ),
        subtitle: helper == null
            ? null
            : Text(helper!, style: MarginTypography.micro),
        iconColor: MarginColors.textMuted,
        collapsedIconColor: MarginColors.textMuted,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: children,
            ),
          ),
        ],
      ),
    );
  }
}

class _BulletGroup extends StatelessWidget {
  final String title;
  final List<String> items;
  final Color color;
  final IconData icon;

  const _BulletGroup({
    required this.title,
    required this.items,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 6),
              Text(title, style: MarginTypography.label.copyWith(color: color)),
            ],
          ),
          const SizedBox(height: 5),
          ...items.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 4, left: 20),
              child: Text(
                item,
                style: MarginTypography.bodySmall.copyWith(
                  color: MarginColors.textPrimary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProvenancePanel extends StatelessWidget {
  final AnalysisResult analysis;

  const _ProvenancePanel({required this.analysis});

  @override
  Widget build(BuildContext context) {
    final meta = analysis.metadata;
    final cloud = meta.source == ExecutionSource.cloud;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: MarginColors.surfaceInset,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: MarginColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                cloud ? Icons.cloud_outlined : Icons.memory_rounded,
                size: 14,
                color: cloud ? MarginColors.sky : MarginColors.mint,
              ),
              const SizedBox(width: 6),
              Text(
                cloud ? 'Generated by cloud AI' : 'Generated on this device',
                style: MarginTypography.micro.copyWith(
                  color: cloud ? MarginColors.sky : MarginColors.mint,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            [
              if (meta.provider.isNotEmpty) 'Provider: ${meta.provider}',
              if (meta.model.isNotEmpty) 'Model: ${meta.model}',
              'Status: ${meta.status.name}',
            ].join(' · '),
            style: MarginTypography.micro,
          ),
          const SizedBox(height: 4),
          Text(
            'Suggestions can be wrong. You are the author of what gets saved.',
            style: MarginTypography.micro,
          ),
        ],
      ),
    );
  }
}
