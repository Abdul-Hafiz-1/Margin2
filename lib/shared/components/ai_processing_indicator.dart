import 'package:flutter/material.dart';
import '../../core/services/inference_service.dart';
import '../../theme/colors.dart';
import '../../theme/typography.dart';
import '../../theme/spacing.dart';

class AIProcessingIndicator extends StatelessWidget {
  final VoidCallback? onTap;

  const AIProcessingIndicator({super.key, this.onTap});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: InferenceService.instance,
      builder: (context, _) {
        final service = InferenceService.instance;
        final state = service.connectionState;

        final Color accent;
        final IconData icon;
        final String label;

        switch (state) {
          case AIConnectionState.localReady:
            accent = MarginColors.mint;
            icon = Icons.memory_rounded;
            label = 'On-Device AI';
            break;
          case AIConnectionState.hybridReady:
            accent = MarginColors.mint;
            icon = Icons.bolt_rounded;
            label = 'Hybrid AI';
            break;
          case AIConnectionState.cloudReady:
          case AIConnectionState.localUnavailableCloudFallback:
            accent = MarginColors.sky;
            icon = Icons.cloud_done_outlined;
            label = 'Cloud AI';
            break;
          case AIConnectionState.waitingForPermission:
            accent = MarginColors.butter;
            icon = Icons.privacy_tip_outlined;
            label = 'Consent Needed';
            break;
          case AIConnectionState.offline:
            accent = MarginColors.peach;
            icon = Icons.cloud_off_rounded;
            label = 'Offline';
            break;
          case AIConnectionState.unconfigured:
            accent = MarginColors.textMuted;
            icon = Icons.settings_outlined;
            label = 'AI Setup Needed';
            break;
        }

        return Semantics(
          button: onTap != null,
          label: 'AI status: ${service.getConnectionStateLabel()}',
          child: InkWell(
            onTap: onTap,
            borderRadius: MarginRadii.pillRadius,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.12),
                borderRadius: MarginRadii.pillRadius,
                border: Border.all(
                  color: accent.withValues(alpha: 0.35),
                  width: 1,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 13, color: accent),
                  const SizedBox(width: 5),
                  Text(
                    label,
                    style: MarginTypography.caption.copyWith(
                      color: accent,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
