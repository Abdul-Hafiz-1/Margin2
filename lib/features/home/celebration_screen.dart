import 'package:flutter/material.dart';

import '../../theme/colors.dart';
import '../../theme/typography.dart';

class CelebrationScreen extends StatelessWidget {
  final VoidCallback onDismiss;
  final String? milestoneTitle;

  const CelebrationScreen({
    super.key,
    required this.onDismiss,
    this.milestoneTitle,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MarginColors.canvas,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: MarginColors.mint.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: MarginColors.mint.withValues(alpha: 0.3),
                      ),
                    ),
                    child: const Icon(
                      Icons.check_rounded,
                      size: 26,
                      color: MarginColors.mint,
                    ),
                  ),
                  const SizedBox(height: 22),
                  Text('Done', style: MarginTypography.displayMedium),
                  const SizedBox(height: 10),
                  Text(
                    milestoneTitle ?? 'This work is complete.',
                    style: MarginTypography.bodyLarge.copyWith(
                      color: MarginColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'It is saved in encrypted local storage on this device. Nothing was sent anywhere.',
                    style: MarginTypography.bodySmall,
                  ),
                  const SizedBox(height: 28),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: onDismiss,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 48),
                      ),
                      child: const Text('Back to workspace'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
