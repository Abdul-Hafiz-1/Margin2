import 'package:flutter/material.dart';

import '../../core/models/models.dart';
import '../../theme/colors.dart';
import '../../theme/spacing.dart';
import '../../theme/typography.dart';

class ProjectCard extends StatelessWidget {
  final Project project;
  final VoidCallback onTap;
  final bool isHorizontalCompact;
  final double? progressOverride;
  final int? openTaskCount;
  final int? totalTaskCount;

  const ProjectCard({
    super.key,
    required this.project,
    required this.onTap,
    this.isHorizontalCompact = false,
    this.progressOverride,
    this.openTaskCount,
    this.totalTaskCount,
  });

  IconData _getIcon(String iconName) {
    switch (iconName) {
      case 'sparkles':
        return Icons.auto_awesome_rounded;
      case 'play':
        return Icons.play_arrow_rounded;
      case 'shirt':
        return Icons.checkroom_rounded;
      case 'leaf':
        return Icons.spa_rounded;
      default:
        return Icons.folder_open_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = MarginColors.lavender;
    final progress = progressOverride;

    if (isHorizontalCompact) {
      return InkWell(
        onTap: onTap,
        borderRadius: MarginRadii.cardRadius,
        child: Container(
          width: 196,
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: MarginColors.surface,
            borderRadius: MarginRadii.cardRadius,
            border: Border.all(color: MarginColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(_getIcon(project.iconName), color: accent, size: 17),
                  const Spacer(),
                  if (progress != null)
                    Text(
                      '${(progress * 100).round()}%',
                      style: MarginTypography.micro.copyWith(color: accent),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                project.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: MarginTypography.bodyMediumBold,
              ),
              const SizedBox(height: 3),
              Text(
                project.category,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: MarginTypography.micro,
              ),
              if (progress != null) ...[
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: progress,
                    backgroundColor: MarginColors.surfaceHover,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      MarginColors.lavenderMuted,
                    ),
                    minHeight: 3,
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    }

    return Semantics(
      button: true,
      label:
          'Project ${project.name}. ${progress != null ? '${(progress * 100).round()} percent complete.' : 'No tasks yet.'}',
      child: InkWell(
        onTap: onTap,
        borderRadius: MarginRadii.cardRadius,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: MarginColors.lavenderGhost,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: MarginColors.lavender.withValues(alpha: 0.22),
                      ),
                    ),
                    child: Icon(_getIcon(project.iconName), color: accent, size: 17),
                  ),
                  const SizedBox(width: 12),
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
                        const SizedBox(height: 2),
                        Text(
                          project.category,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: MarginTypography.micro,
                        ),
                      ],
                    ),
                  ),
                  if (progress != null)
                    Text(
                      '${(progress * 100).round()}%',
                      style: MarginTypography.caption.copyWith(
                        color: MarginColors.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
              if (project.description.trim().isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  project.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: MarginTypography.bodySmall.copyWith(
                    color: MarginColors.textSecondary,
                    height: 1.5,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 5,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (project.nextMilestone.trim().isNotEmpty)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.flag_outlined,
                          size: 12,
                          color: MarginColors.textFaint,
                        ),
                        const SizedBox(width: 4),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 220),
                          child: Text(
                            project.nextMilestone,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: MarginTypography.micro,
                          ),
                        ),
                      ],
                    ),
                  if (totalTaskCount != null)
                    Text(
                      openTaskCount == null
                          ? '$totalTaskCount tasks'
                          : '$openTaskCount of $totalTaskCount open',
                      style: MarginTypography.micro,
                    ),
                  if (project.memberCount > 1)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.people_outline_rounded,
                          size: 12,
                          color: MarginColors.sky,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          '${project.memberCount}',
                          style: MarginTypography.micro.copyWith(
                            color: MarginColors.sky,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
              if (progress != null) ...[
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: progress,
                    backgroundColor: MarginColors.surfaceHover,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      MarginColors.lavenderMuted,
                    ),
                    minHeight: 3,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
