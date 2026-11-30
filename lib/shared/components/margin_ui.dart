import 'dart:ui';

import 'package:flutter/material.dart';

import '../../core/models/models.dart';
import '../../core/services/workspace_service.dart';
import '../../theme/colors.dart';
import '../../theme/spacing.dart';
import '../../theme/typography.dart';

/// A calm, consistently constrained page body. Long-form content never
/// stretches to the full width of a desktop window.
class MarginPageBody extends StatelessWidget {
  final Widget child;
  final double maxWidth;
  final EdgeInsetsGeometry padding;
  final ScrollPhysics? physics;
  final bool fill;

  const MarginPageBody({
    super.key,
    required this.child,
    this.maxWidth = 760,
    this.padding = const EdgeInsets.fromLTRB(20, 8, 20, 40),
    this.physics,
    this.fill = false,
  });

  @override
  Widget build(BuildContext context) {
    final content = Padding(padding: padding, child: child);
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: fill ? content : content,
      ),
    );
  }
}

/// Page-level heading block: a small eyebrow, an editorial title and an
/// optional supporting sentence. Used instead of an AppBar title on content
/// screens so the hierarchy is explicit.
class MarginPageHeader extends StatelessWidget {
  final String? eyebrow;
  final String title;
  final String? description;
  final List<Widget> actions;
  final Widget? leading;

  const MarginPageHeader({
    super.key,
    this.eyebrow,
    required this.title,
    this.description,
    this.actions = const [],
    this.leading,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: 8)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (eyebrow != null) ...[
                    Text(
                      eyebrow!.toUpperCase(),
                      style: MarginTypography.overline,
                    ),
                    const SizedBox(height: 6),
                  ],
                  Semantics(
                    header: true,
                    child: Text(title, style: MarginTypography.displaySmall),
                  ),
                ],
              ),
            ),
            if (actions.isNotEmpty) ...[
              const SizedBox(width: 12),
              Wrap(spacing: 6, children: actions),
            ],
          ],
        ),
        if (description != null) ...[
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Text(description!, style: MarginTypography.bodyMedium),
          ),
        ],
      ],
    );
  }
}

class MarginSectionHeader extends StatelessWidget {
  final String title;
  final String? detail;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Widget? trailing;

  const MarginSectionHeader({
    super.key,
    required this.title,
    this.detail,
    this.actionLabel,
    this.onAction,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 4,
          children: [
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 2,
              children: [
                Semantics(
                  header: true,
                  child: Text(title, style: MarginTypography.headingSmall),
                ),
                if (detail != null)
                  Text(
                    detail!,
                    style: MarginTypography.caption,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
            if (trailing != null || (actionLabel != null && onAction != null))
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  ?trailing,
                  if (actionLabel != null && onAction != null)
                    TextButton(
                      onPressed: onAction,
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        minimumSize: const Size(0, 36),
                        tapTargetSize: MaterialTapTargetSize.padded,
                      ),
                      child: Text(actionLabel!),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// Shows where the user is working and whether it is private or shared.
/// It is informational, never a fake toggle.
class MarginScopePill extends StatelessWidget {
  final bool compact;
  final bool showRole;

  const MarginScopePill({
    super.key,
    this.compact = false,
    this.showRole = false,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: WorkspaceService.instance,
      builder: (context, _) {
        final ws = WorkspaceService.instance;
        final workspace = ws.activeWorkspace;
        final shared = workspace != null && !workspace.isPersonal;
        final accent = shared ? MarginColors.sky : MarginColors.mint;
        final label = workspace?.name ?? 'Personal workspace';
        final role = ws.currentRole.name;
        return Semantics(
          label: shared
              ? 'Shared workspace $label, your role is $role'
              : 'Personal workspace, private to you',
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 9 : 11,
              vertical: compact ? 5 : 7,
            ),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: accent.withValues(alpha: 0.28)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  shared ? Icons.group_outlined : Icons.lock_outline_rounded,
                  size: compact ? 13 : 14,
                  color: accent,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    compact
                        ? (shared ? 'Shared' : 'Personal')
                        : (showRole && shared ? '$label · $role' : label),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: MarginTypography.micro.copyWith(
                      color: accent,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class MarginTag extends StatelessWidget {
  final String label;
  final Color color;
  final IconData? icon;
  final bool subtle;

  const MarginTag({
    super.key,
    required this.label,
    this.color = MarginColors.textSecondary,
    this.icon,
    this.subtle = true,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
      decoration: BoxDecoration(
        color: subtle ? color.withValues(alpha: 0.09) : color,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(
          color: subtle ? color.withValues(alpha: 0.26) : Colors.transparent,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(
              icon,
              size: 12,
              color: subtle ? color : MarginColors.textOnAccent,
            ),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: MarginTypography.micro.copyWith(
              color: subtle ? color : MarginColors.textOnAccent,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

enum MarginNoticeTone { info, success, warning, error }

class MarginNotice extends StatelessWidget {
  final String message;
  final MarginNoticeTone tone;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool dismissible;
  final VoidCallback? onDismiss;

  const MarginNotice({
    super.key,
    required this.message,
    this.tone = MarginNoticeTone.info,
    this.actionLabel,
    this.onAction,
    this.dismissible = false,
    this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    final (color, icon) = switch (tone) {
      MarginNoticeTone.info => (MarginColors.sky, Icons.info_outline_rounded),
      MarginNoticeTone.success => (
        MarginColors.mint,
        Icons.check_circle_outline_rounded,
      ),
      MarginNoticeTone.warning => (
        MarginColors.butter,
        Icons.warning_amber_rounded,
      ),
      MarginNoticeTone.error => (
        MarginColors.error,
        Icons.error_outline_rounded,
      ),
    };

    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 11, 10, 11),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.09),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Icon(icon, size: 17, color: color),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                message,
                style: MarginTypography.bodySmall.copyWith(
                  color: MarginColors.textPrimary,
                ),
              ),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(width: 8),
              TextButton(
                onPressed: onAction,
                style: TextButton.styleFrom(
                  foregroundColor: color,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(0, 32),
                ),
                child: Text(actionLabel!),
              ),
            ],
            if (dismissible) ...[
              const SizedBox(width: 2),
              IconButton(
                onPressed: onDismiss,
                tooltip: 'Dismiss',
                iconSize: 16,
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A solid card for real content. One border, no gradient, no glow.
class MarginCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final Border? border;
  final VoidCallback? onTap;
  final bool dense;

  const MarginCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color,
    this.border,
    this.onTap,
    this.dense = false,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(dense ? 14 : MarginRadii.card);
    final borderSide = border?.top ?? const BorderSide(color: MarginColors.border);

    return Material(
      color: color ?? MarginColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: borderSide,
      ),
      clipBehavior: Clip.antiAlias,
      child: onTap == null
          ? Padding(padding: padding, child: child)
          : InkWell(
              onTap: onTap,
              borderRadius: radius,
              child: Padding(padding: padding, child: child),
            ),
    );
  }
}

/// Frosted surface reserved for floating navigation, sheets and command
/// surfaces. Never used behind long-form text.
class MarginGlassSurface extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? tint;

  const MarginGlassSurface({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = MarginRadii.sheet,
    this.tint,
  });

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final surface = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: tint ?? MarginColors.glassTint,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: MarginColors.glassBorder),
        boxShadow: MarginShadows.floating,
      ),
      child: child,
    );
    if (reduce) return surface;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: surface,
      ),
    );
  }
}

/// A standard bottom sheet shell with a grab handle and keyboard padding.
class MarginSheet extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool scrollable;

  const MarginSheet({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(20, 10, 20, 24),
    this.scrollable = false,
  });

  @override
  Widget build(BuildContext context) {
    final body = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 36,
            height: 4,
            margin: const EdgeInsets.only(bottom: 14),
            decoration: BoxDecoration(
              color: MarginColors.borderStrong,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
        Flexible(child: child),
      ],
    );

    final sheet = Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          color: MarginColors.surfaceHigh,
          borderRadius: MarginRadii.sheetRadius,
          border: Border.all(color: MarginColors.borderLight),
        ),
        child: body,
      ),
    );

    return scrollable
        ? SingleChildScrollView(child: sheet)
        : SafeArea(top: false, child: sheet);
  }
}

class MarginEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;
  final String? actionLabel;
  final VoidCallback? onAction;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  const MarginEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    this.actionLabel,
    this.onAction,
    this.secondaryLabel,
    this.onSecondary,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
            child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: MarginColors.surfaceHigh,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: MarginColors.border),
                ),
                child: Icon(icon, size: 24, color: MarginColors.textSecondary),
              ),
              const SizedBox(height: 18),
              Text(
                title,
                textAlign: TextAlign.center,
                style: MarginTypography.headingSmall,
              ),
              const SizedBox(height: 6),
              Text(
                description,
                textAlign: TextAlign.center,
                style: MarginTypography.bodySmall,
              ),
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: 18),
                FilledButton(onPressed: onAction, child: Text(actionLabel!)),
              ],
              if (secondaryLabel != null && onSecondary != null) ...[
                const SizedBox(height: 6),
                TextButton(
                  onPressed: onSecondary,
                  child: Text(secondaryLabel!),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
    );
  }
}

/// A key-value row used in settings, analysis provenance and project facts.
class MarginFactRow extends StatelessWidget {
  final String label;
  final String value;
  final Widget? trailing;

  const MarginFactRow({
    super.key,
    required this.label,
    required this.value,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 132,
            child: Text(label, style: MarginTypography.caption),
          ),
          Expanded(
            child: Text(
              value,
              style: MarginTypography.bodySmall.copyWith(
                color: MarginColors.textPrimary,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Human date helper shared by journal, projects and tasks.
String marginRelativeDate(DateTime date) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final target = DateTime(date.year, date.month, date.day);
  final diff = target.difference(today).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Tomorrow';
  if (diff == -1) return 'Yesterday';
  if (diff < -1 && diff > -7) return '${-diff} days ago';
  if (diff > 1 && diff < 7) return 'In $diff days';
  return '${date.day}/${date.month}/${date.year}';
}

String marginClock(DateTime date) {
  final h = date.hour.toString().padLeft(2, '0');
  final m = date.minute.toString().padLeft(2, '0');
  return '$h:$m';
}

/// Returns the project's progress from real task completion, or null when
/// there are no tasks to measure. Never invents a percentage.
double? marginProjectProgress(Project project, List<TaskItem> tasks) {
  final scoped = tasks.where((t) => t.projectId == project.id).toList();
  if (scoped.isEmpty) return null;
  final done = scoped.where((t) => t.isCompleted).length;
  return done / scoped.length;
}

Color marginPriorityColor(TaskPriority priority) {
  switch (priority) {
    case TaskPriority.high:
      return MarginColors.peach;
    case TaskPriority.medium:
      return MarginColors.butter;
    case TaskPriority.low:
      return MarginColors.textMuted;
  }
}
