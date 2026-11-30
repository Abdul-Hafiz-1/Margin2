import 'package:flutter/material.dart';
import '../../core/services/audio_capture_service.dart';
import '../../core/services/inference_service.dart';
import '../../theme/colors.dart';
import '../../theme/typography.dart';
import '../../theme/spacing.dart';

class PermissionsScreen extends StatefulWidget {
  final VoidCallback onContinue;
  final PermissionChecker? permissionChecker;

  const PermissionsScreen({
    super.key,
    required this.onContinue,
    this.permissionChecker,
  });

  @override
  State<PermissionsScreen> createState() => _PermissionsScreenState();
}

class _PermissionsScreenState extends State<PermissionsScreen> {
  late final PermissionChecker _permissionChecker;
  MicPermissionState _micState = MicPermissionState.unknown;
  bool _localAiEnabled = true;
  bool _cloudConsentEnabled = false;

  @override
  void initState() {
    super.initState();
    _permissionChecker = widget.permissionChecker ?? DevicePermissionChecker();
    _localAiEnabled = InferenceService.instance.preferLocal;
    _cloudConsentEnabled = InferenceService.instance.hasCloudConsent;
    _checkMicStatus();
  }

  Future<void> _checkMicStatus() async {
    final status = await _permissionChecker.checkMicrophonePermission();
    if (mounted) {
      setState(() => _micState = status);
    }
  }

  Future<void> _requestMicPermission() async {
    final status = await _permissionChecker.requestMicrophonePermission();
    if (mounted) {
      setState(() => _micState = status);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isMicGranted = _micState == MicPermissionState.granted;

    return Scaffold(
      backgroundColor: MarginColors.background,
      appBar: AppBar(
        backgroundColor: MarginColors.background,
        title: Text('Privacy & Controls', style: MarginTypography.headingMedium),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 12),
              Text(
                'You are always in control of your thoughts.',
                style: MarginTypography.headingLarge,
              ),
              const SizedBox(height: 8),
              Text(
                'MARGIN is built around mindful privacy. Permissions and cloud AI are only used when you explicitly grant them.',
                style: MarginTypography.bodyMedium,
              ),
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: MarginColors.surface,
                  borderRadius: MarginRadii.cardRadius,
                  border: Border.all(
                    color: isMicGranted
                        ? MarginColors.mint.withValues(alpha: 0.5)
                        : MarginColors.border,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.mic_rounded,
                      color: isMicGranted
                          ? MarginColors.mint
                          : MarginColors.lavender,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Microphone Access',
                              style: MarginTypography.bodyMediumBold),
                          const SizedBox(height: 2),
                          Text(
                            _micStatusLabel(),
                            style: MarginTypography.caption.copyWith(
                              color: isMicGranted
                                  ? MarginColors.mint
                                  : MarginColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!isMicGranted)
                      TextButton(
                        onPressed: _micState ==
                                MicPermissionState.permanentlyDenied
                            ? () => _permissionChecker.openSettings()
                            : _requestMicPermission,
                        child: Text(
                          _micState == MicPermissionState.permanentlyDenied
                              ? 'Settings'
                              : 'Allow',
                        ),
                      )
                    else
                      const Icon(Icons.check_circle_rounded,
                          color: MarginColors.mint, size: 20),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Container(
                decoration: BoxDecoration(
                  color: MarginColors.surface,
                  borderRadius: MarginRadii.cardRadius,
                  border: Border.all(color: MarginColors.border),
                ),
                child: Column(
                  children: [
                    SwitchListTile(
                      title: Text('Prefer On-Device AI',
                          style: MarginTypography.bodyMediumBold),
                      subtitle: Text(
                        'Uses native on-device models when supported by your hardware.',
                        style: MarginTypography.caption,
                      ),
                      activeTrackColor: MarginColors.lavender,
                      value: _localAiEnabled,
                      onChanged: (val) {
                        setState(() => _localAiEnabled = val);
                        InferenceService.instance.setPreferLocal(val);
                      },
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      title: Text('Cloud AI Consent (Firebase AI)',
                          style: MarginTypography.bodyMediumBold),
                      subtitle: Text(
                        'Allows thoughts and recordings to be sent to Firebase for analysis or transcription.',
                        style: MarginTypography.caption,
                      ),
                      activeTrackColor: MarginColors.lavender,
                      value: _cloudConsentEnabled,
                      onChanged: (val) {
                        setState(() => _cloudConsentEnabled = val);
                        InferenceService.instance.setCloudConsent(val);
                      },
                    ),
                  ],
                ),
              ),
              const Spacer(),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: widget.onContinue,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: MarginColors.lavender,
                    foregroundColor: MarginColors.background,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: MarginRadii.buttonRadius,
                    ),
                  ),
                  child: const Text('Continue'),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  String _micStatusLabel() {
    switch (_micState) {
      case MicPermissionState.granted:
        return 'Granted — ready for voice thought capture.';
      case MicPermissionState.denied:
        return 'Not granted — tap Allow to enable voice memos.';
      case MicPermissionState.permanentlyDenied:
        return 'Permanently denied — enable in system Settings.';
      case MicPermissionState.unsupported:
        return 'Microphone unavailable on this platform.';
      case MicPermissionState.unknown:
        return 'Tap Allow to check and grant microphone access.';
    }
  }
}
