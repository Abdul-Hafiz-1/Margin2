import 'package:flutter/material.dart';
import '../../theme/colors.dart';
import '../../theme/typography.dart';
import '../../shared/components/margin_mark.dart';

class SplashScreen extends StatefulWidget {
  final VoidCallback onContinue;

  const SplashScreen({super.key, required this.onContinue});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 2400), () {
      if (mounted) {
        widget.onContinue();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MarginColors.background,
      body: Container(
        decoration: const BoxDecoration(
          gradient: MarginColors.splashGradient,
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: (constraints.maxHeight - 48).clamp(0.0, double.infinity),
                  ),
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const MarginMark(
                          state: MarginState.idle,
                          size: 96,
                        ),
                        const SizedBox(height: 24),
                        Text(
                          'MARGIN',
                          style: MarginTypography.displayLarge.copyWith(
                            letterSpacing: 3.5,
                            fontWeight: FontWeight.w800,
                            color: MarginColors.lavender,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Think freely. Make things happen.',
                          textAlign: TextAlign.center,
                          style: MarginTypography.bodyLarge.copyWith(
                            color: MarginColors.textSecondary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 36),
                        SizedBox(
                          width: 120,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: const LinearProgressIndicator(
                              backgroundColor: MarginColors.elevated,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                MarginColors.lavender,
                              ),
                              minHeight: 3,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
