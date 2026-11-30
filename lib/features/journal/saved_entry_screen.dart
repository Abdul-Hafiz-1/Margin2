import 'package:flutter/material.dart';

import '../../core/models/models.dart';
import '../../core/services/state_service.dart';
import '../../core/services/workspace_service.dart';
import '../../shared/components/margin_ui.dart';
import '../../shared/components/task_tile.dart';
import '../../theme/colors.dart';
import '../../theme/typography.dart';

class SavedEntryScreen extends StatelessWidget {
  final JournalEntry entry;
  final VoidCallback onEdit;
  final VoidCallback onAnalyze;
  final VoidCallback? onAnalyzeWithCloud;
  final VoidCallback onDeleted;
  final ValueChanged<Project>? onOpenProject;
  final ValueChanged<AnalysisResult>? onOpenAnalysis;

  const SavedEntryScreen({
    super.key,
    required this.entry,
    required this.onEdit,
    required this.onAnalyze,
    this.onAnalyzeWithCloud,
    required this.onDeleted,
    this.onOpenProject,
    this.onOpenAnalysis,
  });

  JournalEntry _current() {
    return StateService.instance.journalEntries
            .where((e) => e.id == entry.id)
            .firstOrNull ??
        entry;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        StateService.instance,
        WorkspaceService.instance,
      ]),
      builder: (context, _) {
        final current = _current();
        final state = StateService.instance;
        final project = state.projects
            .where(
              (p) =>
                  p.id == current.linkedProjectId ||
                  current.linkedProjectIds.contains(p.id),
            )
            .firstOrNull;
        final tasks = state.tasks
            .where((t) => t.sourceJournalId == current.id)
            .toList();
        final decisions = state.decisions
            .where((d) => d.sourceJournalId == current.id)
            .toList();
        final shared = current.workspaceId != null &&
            current.workspaceId != 'personal_local';
        final workspaceName = shared
            ? (WorkspaceService.instance.workspaces
                    .where((w) => w.id == current.workspaceId)
                    .firstOrNull
                    ?.name ??
                'Shared workspace')
            : 'Personal workspace';

        return Scaffold(
          backgroundColor: MarginColors.canvas,
          appBar: AppBar(
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_rounded),
              tooltip: 'Back',
              onPressed: () => Navigator.maybePop(context),
            ),
            title: Text('Thought', style: MarginTypography.headingSmall),
            actions: [
              IconButton(
                onPressed: onEdit,
                tooltip: 'Edit thought',
                icon: const Icon(Icons.edit_outlined, size: 20),
              ),
              IconButton(
                onPressed: () => _confirmDelete(context, current),
                tooltip: 'Delete thought',
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  size: 20,
                  color: MarginColors.textSecondary,
                ),
              ),
              const SizedBox(width: 6),
            ],
          ),
          body: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 44),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        current.title.isEmpty ? 'Untitled thought' : current.title,
                        style: MarginTypography.displaySmall,
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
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
                                workspaceName,
                                style: MarginTypography.micro.copyWith(
                                  color: shared
                                      ? MarginColors.sky
                                      : MarginColors.mint,
                                ),
                              ),
                            ],
                          ),
                          Text('·', style: MarginTypography.micro),
                          Text(
                            '${marginRelativeDate(current.createdAt)} at ${marginClock(current.createdAt)}',
                            style: MarginTypography.micro,
                          ),
                          if (current.isVoice) ...[
                            Text('·', style: MarginTypography.micro),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.mic_none_rounded,
                                  size: 12,
                                  color: MarginColors.lavender,
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  'Voice note',
                                  style: MarginTypography.micro.copyWith(
                                    color: MarginColors.lavender,
                                  ),
                                ),
                              ],
                            ),
                          ],
                          if (project != null) ...[
                            Text('·', style: MarginTypography.micro),
                            InkWell(
                              onTap: onOpenProject == null
                                  ? null
                                  : () => onOpenProject!(project),
                              child: Text(
                                project.name,
                                style: MarginTypography.micro.copyWith(
                                  color: MarginColors.sky,
                                  decoration: TextDecoration.underline,
                                  decorationColor: MarginColors.sky,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 22),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: MarginColors.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: MarginColors.border),
                        ),
                        child: SelectableText(
                          current.content.isEmpty
                              ? 'No transcript or text was saved with this thought.'
                              : current.content,
                          style: MarginTypography.journal,
                        ),
                      ),
                      if (current.audioFilePath != null) ...[
                        const SizedBox(height: 14),
                        _AudioPanel(entry: current),
                      ],
                      if (current.originalCapturedText.trim().isNotEmpty &&
                          current.originalCapturedText.trim() !=
                              current.content.trim()) ...[
                        const SizedBox(height: 14),
                        _OriginalText(entry: current),
                      ],
                      if (current.attachments.isNotEmpty) ...[
                        const SizedBox(height: 18),
                        const MarginSectionHeader(title: 'Attachments'),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: current.attachments
                              .map(
                                (att) => MarginTag(
                                  label: att.fileName,
                                  color: MarginColors.textSecondary,
                                  icon: Icons.attach_file_rounded,
                                ),
                              )
                              .toList(),
                        ),
                      ],
                      const SizedBox(height: 26),
                      if (current.isAnalyzed) ...[
                        MarginSectionHeader(
                          title: 'Review',
                          actionLabel: 'Re-analyse',
                          onAction: current.content.trim().isEmpty
                              ? null
                              : onAnalyze,
                        ),
                        if (onAnalyzeWithCloud != null &&
                            current.content.trim().isNotEmpty) ...[
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: OutlinedButton.icon(
                              onPressed: onAnalyzeWithCloud,
                              icon: const Icon(
                                Icons.cloud_outlined,
                                size: 16,
                              ),
                              label: const Text('Analyze with Cloud AI'),
                            ),
                          ),
                        ],
                        _AnalysisSummary(
                          entry: current,
                          onOpenAnalysis: onOpenAnalysis,
                        ),
                        if (tasks.isNotEmpty) ...[
                          const SizedBox(height: 20),
                          MarginSectionHeader(
                            title: 'Tasks from this thought',
                            detail: '${tasks.length}',
                          ),
                          ...tasks.map(
                            (task) => TaskTile(
                              task: task,
                              onToggle: () => StateService.instance
                                  .toggleTaskCompletion(task.id),
                            ),
                          ),
                        ],
                        if (decisions.isNotEmpty) ...[
                          const SizedBox(height: 20),
                          const MarginSectionHeader(title: 'Decisions recorded'),
                          ...decisions.map(
                            (decision) => Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Icon(
                                    Icons.check_circle_outline_rounded,
                                    size: 16,
                                    color: MarginColors.mint,
                                  ),
                                  const SizedBox(width: 9),
                                  Expanded(
                                    child: Text(
                                      decision.title,
                                      style: MarginTypography.bodySmall.copyWith(
                                        color: MarginColors.textPrimary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ] else ...[
                        _ReviewPrompt(
                          canReview: current.content.trim().isNotEmpty,
                          onAnalyze: onAnalyze,
                        ),
                        if (onAnalyzeWithCloud != null &&
                            current.content.trim().isNotEmpty) ...[
                          const SizedBox(height: 10),
                          OutlinedButton.icon(
                            onPressed: onAnalyzeWithCloud,
                            icon: const Icon(Icons.cloud_outlined, size: 16),
                            label: const Text('Analyze with Cloud AI'),
                          ),
                        ],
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

  Future<void> _confirmDelete(BuildContext context, JournalEntry current) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this thought?'),
        content: const Text(
          'The thought will be removed from this device. Projects and tasks created from it stay where they are. This cannot be undone.',
        ),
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
      await StateService.instance.deleteJournalEntry(current.id);
      onDeleted();
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not delete this thought. $e')),
      );
    }
  }
}

class _AudioPanel extends StatelessWidget {
  final JournalEntry entry;

  const _AudioPanel({required this.entry});

  @override
  Widget build(BuildContext context) {
    final seconds = entry.audioDurationSeconds;
    final label =
        '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
    return MarginCard(
      color: MarginColors.surfaceInset,
      padding: const EdgeInsets.all(13),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: MarginColors.lavenderGhost,
              borderRadius: BorderRadius.circular(9),
            ),
            child: const Icon(
              Icons.graphic_eq_rounded,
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
                  'Voice recording · $label',
                  style: MarginTypography.bodySmall.copyWith(
                    color: MarginColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Stored locally. Playback is not available in this build.',
                  style: MarginTypography.micro,
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: null,
            tooltip: 'Playback is not available',
            icon: const Icon(Icons.play_arrow_rounded, size: 20),
          ),
        ],
      ),
    );
  }
}

class _OriginalText extends StatelessWidget {
  final JournalEntry entry;

  const _OriginalText({required this.entry});

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: 8),
        title: Text(
          'Original captured text',
          style: MarginTypography.caption.copyWith(
            color: MarginColors.textSecondary,
          ),
        ),
        iconColor: MarginColors.textMuted,
        collapsedIconColor: MarginColors.textMuted,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: MarginColors.surfaceInset,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: MarginColors.borderSubtle),
            ),
            child: SelectableText(
              entry.originalCapturedText,
              style: MarginTypography.bodySmall.copyWith(height: 1.6),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReviewPrompt extends StatelessWidget {
  final bool canReview;
  final VoidCallback onAnalyze;

  const _ReviewPrompt({required this.canReview, required this.onAnalyze});

  @override
  Widget build(BuildContext context) {
    return MarginCard(
      color: MarginColors.surfaceInset,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Not reviewed yet', style: MarginTypography.headingSmall),
          const SizedBox(height: 4),
          Text(
            canReview
                ? 'Ask MARGIN to suggest tasks, decisions and a project. Nothing is created until you approve each item.'
                : 'Add some text or a transcript before asking for a review.',
            style: MarginTypography.bodySmall,
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: canReview ? onAnalyze : null,
            icon: const Icon(Icons.auto_awesome_rounded, size: 16),
            label: const Text('Review with AI'),
          ),
        ],
      ),
    );
  }
}

class _AnalysisSummary extends StatelessWidget {
  final JournalEntry entry;
  final ValueChanged<AnalysisResult>? onOpenAnalysis;

  const _AnalysisSummary({required this.entry, this.onOpenAnalysis});

  @override
  Widget build(BuildContext context) {
    final insight = entry.insight;
    if (insight == null) {
      return Text(
        'This thought is marked as reviewed, but its summary is not available on this device.',
        style: MarginTypography.bodySmall,
      );
    }
    return FutureBuilder<AnalysisResult?>(
      future: StateService.instance.analysisRepository
          .getLatestForJournal(entry.id),
      builder: (context, snapshot) {
        final analysis = snapshot.data;
        return MarginCard(
          color: MarginColors.surfaceInset,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    insight.isCloudAnalyzed
                        ? Icons.cloud_outlined
                        : Icons.memory_rounded,
                    size: 15,
                    color: insight.isCloudAnalyzed
                        ? MarginColors.sky
                        : MarginColors.mint,
                  ),
                  const SizedBox(width: 7),
                  Text(
                    insight.isCloudAnalyzed ? 'Cloud review' : 'On-device review',
                    style: MarginTypography.micro.copyWith(
                      color: insight.isCloudAnalyzed
                          ? MarginColors.sky
                          : MarginColors.mint,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  if (analysis != null && onOpenAnalysis != null)
                    TextButton(
                      onPressed: () => onOpenAnalysis!(analysis),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(0, 32),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      child: const Text('Open review'),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(insight.ideaDescription, style: MarginTypography.bodySmall),
              if (insight.keyPoints.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text('Observations', style: MarginTypography.label),
                const SizedBox(height: 4),
                ...insight.keyPoints.map(
                  (point) => Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('·  ', style: MarginTypography.bodySmall),
                        Expanded(
                          child: Text(
                            point,
                            style: MarginTypography.bodySmall.copyWith(
                              color: MarginColors.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
