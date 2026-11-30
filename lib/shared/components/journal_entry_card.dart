import 'package:flutter/material.dart';

import '../../core/models/models.dart';
import '../../theme/colors.dart';
import '../../theme/typography.dart';
import 'margin_ui.dart';

/// Journal rows are text-led. The thought is the visual anchor; status and
/// scope are quiet metadata. No oversized decorative cards.
class JournalEntryCard extends StatelessWidget {
  final JournalEntry entry;
  final VoidCallback onTap;
  final VoidCallback onAnalyzeTap;

  const JournalEntryCard({
    super.key,
    required this.entry,
    required this.onTap,
    required this.onAnalyzeTap,
  });

  bool get _shared =>
      entry.workspaceId != null && entry.workspaceId != 'personal_local';

  String get _preview {
    final text = entry.content.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (text.isEmpty) {
      return entry.isVoice ? 'Voice note — transcript not added yet.' : 'Empty thought.';
    }
    return text;
  }

  @override
  Widget build(BuildContext context) {
    final statusColor = entry.isAnalyzed
        ? MarginColors.mint
        : entry.isDraft
            ? MarginColors.butter
            : MarginColors.textMuted;
    final statusLabel = entry.isAnalyzed
        ? 'Analysed'
        : entry.isDraft
            ? 'Draft'
            : 'Unreviewed';

    return Semantics(
      button: true,
      label:
          '${entry.title}. $statusLabel. ${_shared ? 'Shared' : 'Personal'}. ${marginRelativeDate(entry.createdAt)}.',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  if (entry.isVoice)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: Icon(
                        Icons.mic_none_rounded,
                        size: 14,
                        color: MarginColors.lavender,
                      ),
                    ),
                  Expanded(
                    child: Text(
                      entry.title.isEmpty ? 'Untitled thought' : entry.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: MarginTypography.bodyMediumBold,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    marginRelativeDate(entry.createdAt),
                    style: MarginTypography.micro,
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                _preview,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: MarginTypography.bodySmall.copyWith(
                  color: MarginColors.textSecondary,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 5,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 5,
                        height: 5,
                        decoration: BoxDecoration(
                          color: statusColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        statusLabel,
                        style: MarginTypography.micro.copyWith(
                          color: statusColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  Text('·', style: MarginTypography.micro),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _shared ? Icons.group_outlined : Icons.lock_outline_rounded,
                        size: 11,
                        color: _shared ? MarginColors.sky : MarginColors.textMuted,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _shared ? 'Shared' : 'Personal',
                        style: MarginTypography.micro.copyWith(
                          color: _shared ? MarginColors.sky : MarginColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                  if (entry.linkedProjectName != null) ...[
                    Text('·', style: MarginTypography.micro),
                    Text(
                      entry.linkedProjectName!,
                      style: MarginTypography.micro.copyWith(
                        color: MarginColors.textSecondary,
                      ),
                    ),
                  ],
                  if (entry.attachments.isNotEmpty) ...[
                    Text('·', style: MarginTypography.micro),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.attach_file_rounded,
                          size: 11,
                          color: MarginColors.textMuted,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          '${entry.attachments.length}',
                          style: MarginTypography.micro,
                        ),
                      ],
                    ),
                  ],
                ],
              ),
              if (!entry.isAnalyzed && entry.content.trim().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: onAnalyzeTap,
                      style: TextButton.styleFrom(
                        minimumSize: const Size(0, 34),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      icon: const Icon(Icons.auto_awesome_rounded, size: 14),
                      label: const Text('Review with AI'),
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
