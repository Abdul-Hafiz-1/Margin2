import 'package:flutter/material.dart';

import '../../core/models/models.dart';
import '../../core/services/app_preferences.dart';
import '../../core/services/inference_service.dart';
import '../../core/services/state_service.dart';
import '../../shared/components/margin_ui.dart';
import '../../shared/components/task_tile.dart';
import '../../theme/colors.dart';
import '../../theme/spacing.dart';
import '../../theme/typography.dart';

/// Home is a workspace, not a dashboard. It opens with one honest capture
/// control, then shows only what is genuinely waiting for the person.
class HomeDashboardScreen extends StatelessWidget {
  final VoidCallback onOpenCapture;
  final VoidCallback onOpenVoiceCapture;
  final VoidCallback onOpenNotifications;
  final VoidCallback onOpenProfile;
  final ValueChanged<Project> onSelectProject;
  final ValueChanged<JournalEntry> onSelectEntry;
  final VoidCallback onSeeAllProjects;
  final VoidCallback onSeeJournal;
  final VoidCallback onSeeAllTasks;
  final VoidCallback onOpenSearch;

  const HomeDashboardScreen({
    super.key,
    required this.onOpenCapture,
    required this.onOpenVoiceCapture,
    required this.onOpenNotifications,
    required this.onOpenProfile,
    required this.onSelectProject,
    required this.onSelectEntry,
    required this.onSeeAllProjects,
    required this.onSeeJournal,
    required this.onSeeAllTasks,
    required this.onOpenSearch,
  });

  String _salutation() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 18) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        StateService.instance,
        InferenceService.instance,
        AppPreferences.instance,
      ]),
      builder: (context, _) {
        final state = StateService.instance;
        final openTasks =
            state.tasks.where((task) => !task.isCompleted).toList()
              ..sort((a, b) {
                final ad = a.dueDate;
                final bd = b.dueDate;
                if (ad == null && bd == null) return 0;
                if (ad == null) return 1;
                if (bd == null) return -1;
                return ad.compareTo(bd);
              });
        final recent = state.journalEntries.take(3).toList();
        final resume = _resumeTarget(state);
        final screenWidth = MediaQuery.sizeOf(context).width;
        final isDesktopShell = screenWidth >= 900;
        final useTwoColumn = screenWidth >= 920;

        final mainColumn = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _CapturePortal(
              onRecord: onOpenVoiceCapture,
              onWrite: onOpenCapture,
            ),
            const SizedBox(height: 16),
            _WorkflowGuide(
              hasThoughts: state.journalEntries.isNotEmpty,
              hasUnreviewed: state.journalEntries.any((e) => !e.isAnalyzed),
              hasProjects: state.projects.isNotEmpty,
              onReviewLatest: () {
                final target = state.journalEntries
                    .where((e) => !e.isAnalyzed)
                    .firstOrNull;
                if (target != null) {
                  onSelectEntry(target);
                } else {
                  onOpenCapture();
                }
              },
              onOpenProjects: onSeeAllProjects,
            ),
            if (resume != null) ...[
              const SizedBox(height: 26),
              const MarginSectionHeader(title: 'Continue where you left off'),
              _ResumeCard(
                target: resume,
                onTap: () {
                  if (resume.entry != null) {
                    onSelectEntry(resume.entry!);
                  } else if (resume.project != null) {
                    onSelectProject(resume.project!);
                  }
                },
              ),
            ],
            const SizedBox(height: 26),
            MarginSectionHeader(
              title: 'Recent thoughts',
              actionLabel: 'Journal',
              onAction: onSeeJournal,
            ),
            if (recent.isEmpty)
              _EmptyThought(onTap: onOpenCapture)
            else
              ...recent.map(
                (entry) => _ThoughtRow(
                  entry: entry,
                  onTap: () => onSelectEntry(entry),
                ),
              ),
          ],
        );

        final sideColumn = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MarginSectionHeader(
              title: 'Now',
              detail: openTasks.isEmpty ? null : '${openTasks.length} open',
              actionLabel: 'All tasks',
              onAction: onSeeAllTasks,
            ),
            if (openTasks.isEmpty)
              _EmptyHorizonNote(
                text: 'No incomplete tasks right now. Approved actions from your thoughts appear here.',
                actionLabel: 'Open tasks',
                onAction: onSeeAllTasks,
              )
            else
              ...openTasks.take(3).map(
                (task) => TaskTile(
                  task: task,
                  onToggle: () =>
                      StateService.instance.toggleTaskCompletion(task.id),
                ),
              ),
            const SizedBox(height: 26),
            MarginSectionHeader(
              title: 'Projects',
              actionLabel: 'All projects',
              onAction: onSeeAllProjects,
            ),
            if (state.projects.isEmpty)
              _EmptyHorizonNote(
                text: 'Projects are created only when you approve an idea or create one directly.',
                actionLabel: 'View projects',
                onAction: onSeeAllProjects,
              )
            else
              ...state.projects.take(3).map(
                (project) => ProjectRow(
                  project: project,
                  tasks: state.tasks,
                  onTap: () => onSelectProject(project),
                ),
              ),
          ],
        );

        return Scaffold(
          backgroundColor: MarginColors.canvas,
          body: SafeArea(
            bottom: false,
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                isDesktopShell ? 28 : 20,
                isDesktopShell ? 22 : 12,
                isDesktopShell ? 28 : 20,
                44,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: useTwoColumn ? 980 : 720,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (!isDesktopShell) ...[
                        _TopBar(
                          onNotifications: onOpenNotifications,
                          onProfile: onOpenProfile,
                          onSearch: onOpenSearch,
                          hasUnread: state.notifications.any(
                            (item) => !item.isRead,
                          ),
                        ),
                        const SizedBox(height: 28),
                      ],
                      Text(
                        _salutation(),
                        style: MarginTypography.bodySmall.copyWith(
                          color: MarginColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Capture what is on your mind.',
                        style: MarginTypography.displayMedium.copyWith(
                          fontSize: isDesktopShell ? 34 : 30,
                          height: 1.08,
                          letterSpacing: -0.9,
                        ),
                      ),
                      const SizedBox(height: 22),
                      if (useTwoColumn)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(flex: 3, child: mainColumn),
                            const SizedBox(width: 28),
                            Expanded(flex: 2, child: sideColumn),
                          ],
                        )
                      else ...[
                        mainColumn,
                        const SizedBox(height: 26),
                        sideColumn,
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

  _ResumeTarget? _resumeTarget(StateService state) {
    final unanalysed = state.journalEntries
        .where((e) => !e.isAnalyzed && e.content.trim().isNotEmpty)
        .firstOrNull;
    if (unanalysed != null) {
      return _ResumeTarget(
        entry: unanalysed,
        title: unanalysed.title,
        reason: 'Saved but not reviewed yet',
        actionLabel: 'Open thought',
      );
    }
    final project = state.projects
        .where(
          (p) => state.tasks.any((t) => t.projectId == p.id && !t.isCompleted),
        )
        .firstOrNull;
    if (project != null) {
      final open = state.tasks
          .where((t) => t.projectId == project.id && !t.isCompleted)
          .length;
      return _ResumeTarget(
        project: project,
        title: project.name,
        reason: '$open open ${open == 1 ? 'task' : 'tasks'}',
        actionLabel: 'Open project',
      );
    }
    return null;
  }
}

class _ResumeTarget {
  final JournalEntry? entry;
  final Project? project;
  final String title;
  final String reason;
  final String actionLabel;

  const _ResumeTarget({
    this.entry,
    this.project,
    required this.title,
    required this.reason,
    required this.actionLabel,
  });
}

class _WorkflowGuide extends StatelessWidget {
  final bool hasThoughts;
  final bool hasUnreviewed;
  final bool hasProjects;
  final VoidCallback onReviewLatest;
  final VoidCallback onOpenProjects;

  const _WorkflowGuide({
    required this.hasThoughts,
    required this.hasUnreviewed,
    required this.hasProjects,
    required this.onReviewLatest,
    required this.onOpenProjects,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Wrap(
        spacing: 14,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          _StepChip(
            number: '1',
            label: 'Capture thought',
            active: !hasThoughts,
          ),
          _StepChip(
            number: '2',
            label: 'Review AI proposals',
            active: hasUnreviewed,
            onTap: hasUnreviewed ? onReviewLatest : null,
          ),
          _StepChip(
            number: '3',
            label: 'Turn into tasks or projects',
            active: hasProjects,
            onTap: hasProjects ? onOpenProjects : null,
          ),
        ],
      ),
    );
  }
}

class _StepChip extends StatelessWidget {
  final String number;
  final String label;
  final bool active;
  final VoidCallback? onTap;

  const _StepChip({
    required this.number,
    required this.label,
    required this.active,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = active ? MarginColors.lavender : MarginColors.textMuted;
    return LayoutBuilder(
      builder: (context, constraints) {
        final content = ConstrainedBox(
          constraints: BoxConstraints(maxWidth: constraints.maxWidth),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 18,
                height: 18,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: active
                      ? MarginColors.lavender.withValues(alpha: 0.16)
                      : MarginColors.surfaceInset,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  number,
                  style: MarginTypography.micro.copyWith(
                    color: color,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  style: MarginTypography.micro.copyWith(
                    color: active ? MarginColors.textPrimary : MarginColors.textMuted,
                    fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        );
        if (onTap == null) return content;
        return InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 2),
            child: content,
          ),
        );
      },
    );
  }
}

class _EmptyHorizonNote extends StatelessWidget {
  final String text;
  final String actionLabel;
  final VoidCallback onAction;

  const _EmptyHorizonNote({
    required this.text,
    required this.actionLabel,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(text, style: MarginTypography.bodySmall),
          const SizedBox(height: 6),
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              minimumSize: const Size(0, 36),
            ),
            child: Text(actionLabel),
          ),
        ],
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  final VoidCallback onNotifications;
  final VoidCallback onProfile;
  final VoidCallback onSearch;
  final bool hasUnread;

  const _TopBar({
    required this.onNotifications,
    required this.onProfile,
    required this.onSearch,
    required this.hasUnread,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'MARGIN',
                style: MarginTypography.navLabel.copyWith(letterSpacing: 2.6),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 140),
                child: const MarginScopePill(compact: true),
              ),
            ],
          ),
        ),
        const SizedBox(width: 4),
        _IconAction(
          tooltip: 'Search',
          onTap: onSearch,
          icon: Icons.search_rounded,
        ),
        _IconAction(
          tooltip: 'Notifications',
          onTap: onNotifications,
          icon: Icons.notifications_none_rounded,
          showDot: hasUnread,
        ),
        _IconAction(
          tooltip: 'Settings',
          onTap: onProfile,
          icon: Icons.tune_rounded,
        ),
      ],
    );
  }
}

class _IconAction extends StatelessWidget {
  final String tooltip;
  final VoidCallback onTap;
  final IconData icon;
  final bool showDot;

  const _IconAction({
    required this.tooltip,
    required this.onTap,
    required this.icon,
    this.showDot = false,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: SizedBox(
            width: 40,
            height: 40,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Icon(icon, size: 20, color: MarginColors.textSecondary),
                if (showDot)
                  Positioned(
                    top: 9,
                    right: 9,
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
      ),
    );
  }
}

/// The one primary action on Home. Two explicit choices: record or write.
/// There is no hidden gesture and no implied recording state.
class _CapturePortal extends StatelessWidget {
  final VoidCallback onRecord;
  final VoidCallback onWrite;

  const _CapturePortal({required this.onRecord, required this.onWrite});

  @override
  Widget build(BuildContext context) {
    final cloudConsent = InferenceService.instance.hasCloudConsent;
    final captureMode = AppPreferences.instance.captureMode;
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      decoration: BoxDecoration(
        gradient: MarginColors.captureGradient,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: MarginColors.lavender.withValues(alpha: 0.22),
        ),
        boxShadow: reduce ? null : MarginShadows.captureGlow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Capture a thought',
                      style: MarginTypography.headingMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      captureMode == CaptureInteractionMode.hold
                          ? 'Press and hold to speak, or tap for accessible capture.'
                          : 'Tap to start recording, then tap to finish.',
                      style: MarginTypography.bodySmall.copyWith(
                        color: MarginColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              _MicButton(onTap: onRecord, mode: captureMode),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              FilledButton.icon(
                onPressed: onRecord,
                icon: const Icon(Icons.mic_rounded, size: 17),
                label: const Text('Speak'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 42),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                ),
              ),
              OutlinedButton.icon(
                onPressed: onWrite,
                icon: const Icon(Icons.edit_outlined, size: 16),
                label: const Text('Write'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 42),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  side: const BorderSide(color: MarginColors.borderLight),
                ),
              ),
              Semantics(
                label: cloudConsent
                    ? 'Cloud transcription is enabled'
                    : 'Cloud transcription is off',
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 195),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        cloudConsent
                            ? Icons.cloud_outlined
                            : Icons.lock_outline_rounded,
                        size: 13,
                        color: MarginColors.textMuted,
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          cloudConsent
                              ? 'Transcription via cloud AI'
                              : 'Audio stays on this device',
                          style: MarginTypography.micro,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MicButton extends StatelessWidget {
  final VoidCallback onTap;
  final CaptureInteractionMode mode;

  const _MicButton({required this.onTap, required this.mode});

  @override
  Widget build(BuildContext context) {
    final label = mode == CaptureInteractionMode.hold
        ? 'Press and hold to record a voice thought, or tap to open recorder'
        : 'Record a voice thought';
    return Semantics(
      button: true,
      label: label,
      child: Tooltip(
        message: label,
        child: GestureDetector(
          onLongPress: mode == CaptureInteractionMode.hold ? onTap : null,
          child: Material(
            color: MarginColors.lavender,
            shape: const CircleBorder(),
            child: InkWell(
              onTap: onTap,
              customBorder: const CircleBorder(),
              child: const SizedBox(
                width: 58,
                height: 58,
                child: Icon(
                  Icons.mic_rounded,
                  size: 28,
                  color: MarginColors.textOnAccent,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ResumeCard extends StatelessWidget {
  final _ResumeTarget target;
  final VoidCallback onTap;

  const _ResumeCard({required this.target, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return MarginCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: MarginColors.lavenderGhost,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              target.entry != null
                  ? Icons.auto_awesome_outlined
                  : Icons.folder_outlined,
              size: 18,
              color: MarginColors.lavender,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  target.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: MarginTypography.bodyMediumBold,
                ),
                const SizedBox(height: 2),
                Text(target.reason, style: MarginTypography.caption),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            target.actionLabel,
            style: MarginTypography.micro.copyWith(
              color: MarginColors.lavender,
            ),
          ),
          const SizedBox(width: 4),
          const Icon(
            Icons.arrow_forward_rounded,
            size: 15,
            color: MarginColors.lavender,
          ),
        ],
      ),
    );
  }
}

class _ThoughtRow extends StatelessWidget {
  final JournalEntry entry;
  final VoidCallback onTap;

  const _ThoughtRow({required this.entry, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          children: [
            Icon(
              entry.isVoice ? Icons.mic_none_rounded : Icons.notes_rounded,
              size: 15,
              color: entry.isAnalyzed
                  ? MarginColors.mint
                  : MarginColors.textMuted,
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entry.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: MarginTypography.bodyMedium.copyWith(
                      color: MarginColors.textPrimary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    entry.content,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: MarginTypography.micro,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text(
              marginRelativeDate(entry.createdAt),
              style: MarginTypography.micro,
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyThought extends StatelessWidget {
  final VoidCallback onTap;

  const _EmptyThought({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return MarginCard(
      onTap: onTap,
      color: MarginColors.surfaceInset,
      child: Row(
        children: [
          const Icon(
            Icons.edit_note_rounded,
            size: 20,
            color: MarginColors.textMuted,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Nothing here yet. Your first thought can be one sentence.',
              style: MarginTypography.bodySmall,
            ),
          ),
          const Icon(
            Icons.arrow_forward_rounded,
            size: 16,
            color: MarginColors.textMuted,
          ),
        ],
      ),
    );
  }
}

/// A compact project row with progress derived from real tasks.
class ProjectRow extends StatelessWidget {
  final Project project;
  final List<TaskItem> tasks;
  final VoidCallback onTap;

  const ProjectRow({
    super.key,
    required this.project,
    required this.tasks,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final progress = marginProjectProgress(project, tasks);
    final open = tasks
        .where((t) => t.projectId == project.id && !t.isCompleted)
        .length;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          children: [
            const Icon(
              Icons.folder_outlined,
              size: 16,
              color: MarginColors.lavenderMuted,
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
                    style: MarginTypography.bodyMedium.copyWith(
                      color: MarginColors.textPrimary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    progress == null
                        ? 'No tasks yet'
                        : '$open open · ${(progress * 100).round()}% complete',
                    style: MarginTypography.micro,
                  ),
                ],
              ),
            ),
            if (progress != null)
              SizedBox(
                width: 52,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 3,
                    backgroundColor: MarginColors.surfaceHover,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      MarginColors.lavenderMuted,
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
