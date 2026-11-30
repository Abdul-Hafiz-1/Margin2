import 'package:flutter/material.dart';

import '../../theme/colors.dart';
import '../../theme/spacing.dart';
import '../../theme/typography.dart';

class OnboardingScreen extends StatefulWidget {
  final VoidCallback onFinish;
  final VoidCallback? onSkip;

  const OnboardingScreen({super.key, required this.onFinish, this.onSkip});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  int _index = 0;

  static const _slides = <_Slide>[
    _Slide(
      icon: Icons.mic_none_rounded,
      title: 'Capture first, organise later',
      body:
          'Speak or write a thought without choosing a title, project or category. Nothing is analysed or shared until you decide.',
    ),
    _Slide(
      icon: Icons.fact_check_outlined,
      title: 'Review before anything changes',
      body:
          'AI suggestions arrive as a review. You edit, keep or discard each task and decision, then apply only what you chose.',
    ),
    _Slide(
      icon: Icons.lock_outline_rounded,
      title: 'Personal by default',
      body:
          'Your thoughts are encrypted on this device. A shared workspace is opt-in, and MARGIN always shows where you are working.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final slide = _slides[_index];
    final isLast = _index == _slides.length - 1;
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return Scaffold(
      backgroundColor: MarginColors.canvas,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(28, 12, 28, 24),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: (constraints.maxHeight - 36).clamp(0, double.infinity),
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'MARGIN',
                            style: MarginTypography.navLabel.copyWith(
                              letterSpacing: 2.6,
                            ),
                          ),
                          const Spacer(),
                          TextButton(
                            onPressed: widget.onSkip ?? widget.onFinish,
                            child: const Text('Skip'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      AnimatedSwitcher(
                    duration: MarginMotion.duration(
                      context,
                      MarginMotion.standard,
                    ),
                    child: Column(
                      key: ValueKey(_index),
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: MarginColors.lavenderGhost,
                            borderRadius: BorderRadius.circular(15),
                            border: Border.all(
                              color: MarginColors.lavender.withValues(
                                alpha: 0.24,
                              ),
                            ),
                          ),
                          child: Icon(
                            slide.icon,
                            size: 24,
                            color: MarginColors.lavender,
                          ),
                        ),
                        const SizedBox(height: 24),
                        Text(
                          slide.title,
                          style: MarginTypography.displayMedium,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          slide.body,
                          style: MarginTypography.bodyLarge.copyWith(
                            color: MarginColors.textSecondary,
                            height: 1.65,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Row(
                    children: [
                      for (var i = 0; i < _slides.length; i++)
                        AnimatedContainer(
                          duration: reduce
                              ? Duration.zero
                              : MarginMotion.duration(
                                  context,
                                  MarginMotion.fast,
                                ),
                          curve: MarginMotion.curve,
                          margin: const EdgeInsets.only(right: 6),
                          width: i == _index ? 22 : 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: i == _index
                                ? MarginColors.lavender
                                : MarginColors.borderLight,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      const Spacer(),
                      Text(
                        '${_index + 1} of ${_slides.length}',
                        style: MarginTypography.micro,
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () {
                        if (isLast) {
                          widget.onFinish();
                        } else {
                          setState(() => _index++);
                        }
                      },
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 50),
                      ),
                      child: Text(isLast ? 'Start writing' : 'Next'),
                    ),
                  ),
                  if (_index > 0) ...[
                    const SizedBox(height: 4),
                    Center(
                      child: TextButton(
                        onPressed: () => setState(() => _index--),
                        child: const Text('Back'),
                      ),
                    ),
                    ],
                  ],
                ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
    ),
    );
  }
}

class _Slide {
  final IconData icon;
  final String title;
  final String body;

  const _Slide({
    required this.icon,
    required this.title,
    required this.body,
  });
}
