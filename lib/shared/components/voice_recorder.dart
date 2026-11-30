import 'dart:async';
import 'dart:collection';

import 'package:flutter/material.dart';

import '../../core/config/firebase_runtime_config.dart';
import '../../core/models/models.dart';
import '../../core/services/audio_capture_service.dart';
import '../../core/services/inference_service.dart';
import '../../core/services/local_stt_bridge.dart';
import '../../shared/components/margin_ui.dart';
import '../../theme/colors.dart';
import '../../theme/spacing.dart';
import '../../theme/typography.dart';

enum _RecorderPhase {
  checkingPermission,
  permissionDenied,
  permanentlyDenied,
  unsupported,
  recording,
  transcribing,
  reviewTranscript,
}

/// Real voice capture. Every state shown here maps to something that actually
/// happened: permission status, recorder state, or a transcription response.
class VoiceRecorderWidget extends StatefulWidget {
  final ValueChanged<VoiceCaptureResult> onFinished;
  final VoidCallback onCancelled;
  final AudioCaptureService? audioService;

  const VoiceRecorderWidget({
    super.key,
    required this.onFinished,
    required this.onCancelled,
    this.audioService,
  });

  @override
  State<VoiceRecorderWidget> createState() => _VoiceRecorderWidgetState();
}

class _VoiceRecorderWidgetState extends State<VoiceRecorderWidget> {
  late final AudioCaptureService _audioService;
  late final bool _ownsService;
  final TextEditingController _transcriptController = TextEditingController();

  _RecorderPhase _phase = _RecorderPhase.checkingPermission;
  Timer? _timer;
  StreamSubscription<double>? _ampSub;
  int _seconds = 0;
  bool _isPaused = false;
  String? _recordedFilePath;
  String? _errorMessage;
  TranscriptionErrorKind? _errorKind;
  ExecutionSource? _transcriptionSource;
  String? _transcriptionNotice;
  LocalSttProgress? _localProgress;

  final ListQueue<double> _amplitudes = ListQueue.from(List.filled(32, 0.06));

  @override
  void initState() {
    super.initState();
    _ownsService = widget.audioService == null;
    _audioService = widget.audioService ?? AudioCaptureService();
    _initAndStart();
  }

  Future<void> _initAndStart() async {
    setState(() {
      _phase = _RecorderPhase.checkingPermission;
      _errorMessage = null;
    });

    final perm = await _audioService.requestPermission();
    if (!mounted) return;

    switch (perm) {
      case MicPermissionState.denied:
        setState(() => _phase = _RecorderPhase.permissionDenied);
        return;
      case MicPermissionState.permanentlyDenied:
        setState(() => _phase = _RecorderPhase.permanentlyDenied);
        return;
      case MicPermissionState.unsupported:
        setState(() => _phase = _RecorderPhase.unsupported);
        return;
      case MicPermissionState.unknown:
      case MicPermissionState.granted:
        break;
    }

    try {
      await _audioService.startRecording();
      if (!mounted) return;

      _ampSub = _audioService.amplitudeStream.listen((level) {
        if (!mounted || _isPaused) return;
        setState(() {
          if (_amplitudes.length >= 32) _amplitudes.removeFirst();
          _amplitudes.addLast(level.clamp(0.04, 1.0));
        });
      });

      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!_isPaused && mounted) setState(() => _seconds++);
      });

      setState(() => _phase = _RecorderPhase.recording);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _phase = _RecorderPhase.unsupported;
        _errorMessage = 'The microphone could not start. $e';
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _ampSub?.cancel();
    _transcriptController.dispose();
    if (_ownsService) _audioService.dispose();
    super.dispose();
  }

  Future<void> _togglePause() async {
    if (_isPaused) {
      await _audioService.resumeRecording();
    } else {
      await _audioService.pauseRecording();
    }
    if (mounted) setState(() => _isPaused = !_isPaused);
  }

  Future<void> _handleCancel() async {
    _timer?.cancel();
    _ampSub?.cancel();
    await _audioService.cancelRecording();
    if (mounted) widget.onCancelled();
  }

  Future<void> _handleFinishRecording() async {
    _timer?.cancel();
    _ampSub?.cancel();
    final path = await _audioService.stopRecording();
    if (!mounted) return;
    _recordedFilePath = path;
    await _transcribeRecordedAudio();
  }

  Future<void> _transcribeRecordedAudio() async {
    final path = _recordedFilePath;
    if (path == null || path.trim().isEmpty) {
      if (!mounted) return;
      setState(() {
        _transcriptionSource = null;
        _errorKind = TranscriptionErrorKind.noRecording;
        _errorMessage =
            'The recorder did not return an audio file or browser recording.';
        _transcriptionNotice =
            'No usable audio was captured. You can discard and record again, or type a summary below.';
        _phase = _RecorderPhase.reviewTranscript;
      });
      return;
    }

    setState(() {
      _errorMessage = null;
      _errorKind = null;
      _localProgress = const LocalSttProgress(
        stage: 'transcribing',
        detail: 'Preparing on-device speech recognition...',
      );
      _phase = _RecorderPhase.transcribing;
    });

    try {
      final outcome = await _audioService.transcribeRecording(
        path,
        onProgress: _handleLocalProgress,
      );
      _finishTranscriptionSuccess(outcome);
    } on TranscriptionException catch (e) {
      _handleTranscriptionError(e);
    } catch (e) {
      _handleTranscriptionError(
        TranscriptionException(
          TranscriptionErrorKind.providerFailed,
          'On-device transcription failed.',
          detail: '$e',
        ),
      );
    }
  }

  Future<void> _downloadModelAndTranscribe() async {
    final path = _recordedFilePath;
    if (path == null || path.trim().isEmpty) return;

    setState(() {
      _errorMessage = null;
      _errorKind = null;
      _localProgress = const LocalSttProgress(
        stage: 'downloading',
        detail: 'Starting one-time ~75 MB Whisper Tiny English download...',
      );
      _phase = _RecorderPhase.transcribing;
    });

    try {
      final outcome = await _audioService.prepareAndTranscribeLocally(
        path,
        onProgress: _handleLocalProgress,
      );
      _finishTranscriptionSuccess(outcome);
    } on TranscriptionException catch (e) {
      _handleTranscriptionError(e);
    } catch (e) {
      _handleTranscriptionError(
        TranscriptionException(
          TranscriptionErrorKind.providerFailed,
          'Could not download or run the offline speech model.',
          detail: '$e',
        ),
      );
    }
  }

  Future<void> _transcribeWithCloud() async {
    final path = _recordedFilePath;
    if (path == null || path.trim().isEmpty) return;

    setState(() {
      _errorMessage = null;
      _errorKind = null;
      _localProgress = const LocalSttProgress(
        stage: 'cloud',
        detail:
            'Sending this recording to Firebase AI Logic because you explicitly selected cloud transcription.',
      );
      _phase = _RecorderPhase.transcribing;
    });

    try {
      final outcome = await _audioService.transcribeWithCloud(
        path,
        hasCloudConsent: InferenceService.instance.hasCloudConsent,
      );
      _finishTranscriptionSuccess(outcome);
    } on TranscriptionException catch (e) {
      _handleTranscriptionError(e);
    } catch (e) {
      _handleTranscriptionError(
        TranscriptionException(
          TranscriptionErrorKind.providerFailed,
          'Cloud transcription failed.',
          detail: '$e',
        ),
      );
    }
  }

  void _handleLocalProgress(LocalSttProgress progress) {
    if (!mounted) return;
    setState(() => _localProgress = progress);
  }

  void _finishTranscriptionSuccess(TranscriptionOutcome outcome) {
    if (!mounted) return;
    _transcriptController.text = outcome.transcript;
    setState(() {
      _localProgress = null;
      _transcriptionSource = outcome.source;
      _transcriptionNotice = outcome.source == ExecutionSource.local
          ? 'Transcribed on this device. Review or edit before saving.'
          : 'Transcribed in cloud (Firebase AI Logic). Review or edit before saving.';
      _errorMessage = null;
      _errorKind = null;
      _phase = _RecorderPhase.reviewTranscript;
    });
  }

  void _handleTranscriptionError(TranscriptionException e) {
    if (!mounted) return;
    setState(() {
      _localProgress = null;
      _transcriptionSource = null;
      _errorKind = e.kind;
      _errorMessage = e.message;
      _transcriptionNotice = switch (e.kind) {
        TranscriptionErrorKind.noRecording =>
          'No usable audio was captured. Discard to record again, or type a summary below.',
        TranscriptionErrorKind.localModelNotDownloaded =>
          'Your recording is preserved locally. Download the ~75 MB English Whisper model once to transcribe on this device (works offline afterwards), or type a summary below.',
        TranscriptionErrorKind.localUnavailable =>
          'Your recording is preserved locally. ${e.message} Type a summary or save the audio alone.',
        TranscriptionErrorKind.cancelled =>
          'Transcription was cancelled. Your recording is preserved locally.',
        TranscriptionErrorKind.firebaseNotConfigured =>
          'Cloud transcription is not configured in this build. Your recording is preserved locally.',
        TranscriptionErrorKind.cloudConsentRequired =>
          'Your recording is preserved locally. Explicit consent is required before sending audio off-device.',
        TranscriptionErrorKind.networkUnavailable ||
        TranscriptionErrorKind.timeout ||
        TranscriptionErrorKind.emptyResult ||
        TranscriptionErrorKind.providerFailed =>
          'Your recording is preserved locally, but transcription did not finish. Retry below, type a summary, or save the audio alone.',
      };
      _phase = _RecorderPhase.reviewTranscript;
    });
  }

  void _cancelActiveTranscription() {
    _audioService.cancelLocalTranscription();
    if (!mounted) return;
    _handleTranscriptionError(
      const TranscriptionException(
        TranscriptionErrorKind.cancelled,
        'Transcription was cancelled. Your recording is preserved locally.',
      ),
    );
  }

  void _confirmTranscript() {
    widget.onFinished(
      VoiceCaptureResult(
        audioFilePath: _recordedFilePath,
        durationSeconds: _seconds,
        transcript: _transcriptController.text.trim(),
        transcriptionSource: _transcriptionSource,
        transcriptionNotice: _transcriptionNotice,
      ),
    );
  }

  String _formatTime(int sec) {
    final m = (sec ~/ 60).toString().padLeft(2, '0');
    final s = (sec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return MarginSheet(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
      child: AnimatedSize(
        duration: MarginMotion.duration(context, MarginMotion.standard),
        curve: MarginMotion.curve,
        alignment: Alignment.topCenter,
        child: _buildPhaseBody(),
      ),
    );
  }

  Widget _buildPhaseBody() {
    switch (_phase) {
      case _RecorderPhase.checkingPermission:
        return _StatusPanel(
          icon: Icons.mic_none_rounded,
          title: 'Checking microphone access',
          description: 'MARGIN only records while you can see the timer.',
          busy: true,
          actions: [
            TextButton(
              onPressed: widget.onCancelled,
              child: const Text('Write instead'),
            ),
          ],
        );

      case _RecorderPhase.permissionDenied:
      case _RecorderPhase.permanentlyDenied:
        final permanent = _phase == _RecorderPhase.permanentlyDenied;
        return _StatusPanel(
          icon: Icons.mic_off_outlined,
          tone: MarginNoticeTone.warning,
          title: 'Microphone access is off',
          description: permanent
              ? 'Permission was permanently denied. Open system settings to allow MARGIN to record. You can always type instead.'
              : 'MARGIN needs microphone permission to record a voice note. You can still write your thought.',
          actions: [
            OutlinedButton(
              onPressed: widget.onCancelled,
              child: const Text('Write instead'),
            ),
            FilledButton(
              onPressed: permanent
                  ? () => _audioService.permissionChecker.openSettings()
                  : _initAndStart,
              child: Text(permanent ? 'Open settings' : 'Allow microphone'),
            ),
          ],
        );

      case _RecorderPhase.unsupported:
        return _StatusPanel(
          icon: Icons.portable_wifi_off_rounded,
          tone: MarginNoticeTone.error,
          title: 'Recording is unavailable here',
          description: _errorMessage ??
              'No microphone input was detected on this platform. Your writing still works.',
          actions: [
            FilledButton(
              onPressed: widget.onCancelled,
              child: const Text('Return to editor'),
            ),
          ],
        );

      case _RecorderPhase.recording:
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: _isPaused ? MarginColors.warning : MarginColors.error,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  _isPaused ? 'Paused' : 'Recording',
                  style: MarginTypography.caption.copyWith(
                    color: _isPaused ? MarginColors.warning : MarginColors.error,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                Text(
                  _formatTime(_seconds),
                  style: MarginTypography.headingMedium.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            SizedBox(
              height: 64,
              child: CustomPaint(
                painter: _WaveformPainter(
                  amplitudes: _amplitudes.toList(),
                  isPaused: _isPaused,
                  reduceMotion:
                      MediaQuery.maybeDisableAnimationsOf(context) ?? false,
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _handleCancel,
                    icon: const Icon(Icons.close_rounded, size: 17),
                    label: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.outlined(
                  onPressed: _togglePause,
                  tooltip: _isPaused ? 'Resume recording' : 'Pause recording',
                  icon: Icon(
                    _isPaused
                        ? Icons.play_arrow_rounded
                        : Icons.pause_rounded,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _handleFinishRecording,
                    icon: const Icon(Icons.check_rounded, size: 17),
                    label: const Text('Finish'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Audio stays in this app\'s documents folder. Nothing is uploaded unless you have allowed cloud transcription.',
              textAlign: TextAlign.center,
              style: MarginTypography.micro,
            ),
          ],
        );

      case _RecorderPhase.transcribing:
        final p = _localProgress;
        final isDownloading = p?.stage == 'downloading';
        final isLoading = p?.stage == 'loading' || p?.stage == 'decoding';
        final isCloud = p?.stage == 'cloud';
        final percent = p?.percent;
        final mbLoaded = (p?.loadedBytes ?? 0) / (1024 * 1024);
        final mbTotal = (p?.totalBytes ?? 0) / (1024 * 1024);

        final title = isDownloading
            ? 'Downloading offline English model'
            : isLoading
                ? 'Loading on-device speech model'
                : isCloud
                    ? 'Transcribing in the cloud'
                    : 'Transcribing on this device';
        final desc = isDownloading
            ? (mbTotal > 0
                ? 'Downloading Whisper Tiny English (${mbLoaded.toStringAsFixed(1)} / ${mbTotal.toStringAsFixed(1)} MB${percent != null ? ' · ${percent.toStringAsFixed(0)}%' : ''}). Cached locally for offline use.'
                : 'Downloading Whisper Tiny English (~75 MB one-time setup). Cached locally for offline use.')
            : (p?.detail ??
                'Processing your ${_formatTime(_seconds)} recording locally on this device. No audio leaves your device.');

        return _StatusPanel(
          icon: isDownloading
              ? Icons.download_outlined
              : isCloud
                  ? Icons.cloud_upload_outlined
                  : Icons.memory_rounded,
          tone: MarginNoticeTone.info,
          title: title,
          description: desc,
          busy: true,
          progressValue: (isDownloading && percent != null)
              ? (percent / 100.0).clamp(0.0, 1.0)
              : null,
          actions: [
            TextButton(
              onPressed: _cancelActiveTranscription,
              child: const Text('Cancel'),
            ),
          ],
        );

      case _RecorderPhase.reviewTranscript:
        final hasTranscript = _transcriptController.text.trim().isNotEmpty;
        final isCloud = _transcriptionSource == ExecutionSource.cloud;
        final isLocal = _transcriptionSource == ExecutionSource.local;
        final headerTitle = isLocal
            ? 'On-device transcript · review before saving'
            : isCloud
                ? 'Cloud transcript (Firebase AI Logic) · review before saving'
                : switch (_errorKind) {
                    TranscriptionErrorKind.noRecording =>
                      'No audio recorded',
                    TranscriptionErrorKind.localModelNotDownloaded =>
                      'Offline English model not installed',
                    TranscriptionErrorKind.localUnavailable =>
                      'On-device transcription unavailable',
                    TranscriptionErrorKind.cancelled =>
                      'Transcription cancelled · recording preserved',
                    TranscriptionErrorKind.firebaseNotConfigured =>
                      'Cloud transcription not configured',
                    TranscriptionErrorKind.cloudConsentRequired =>
                      'Consent needed for cloud transcription',
                    TranscriptionErrorKind.networkUnavailable =>
                      'Offline · recording preserved',
                    TranscriptionErrorKind.timeout =>
                      'Transcription timed out · recording preserved',
                    TranscriptionErrorKind.emptyResult =>
                      'No speech detected · recording preserved',
                    TranscriptionErrorKind.providerFailed ||
                    null =>
                      'Recording saved · transcript not generated',
                  };
        final needsModelDownload = _recordedFilePath != null &&
            _errorKind == TranscriptionErrorKind.localModelNotDownloaded;
        final canRetryLocal = _recordedFilePath != null &&
            (_errorKind == TranscriptionErrorKind.networkUnavailable ||
                _errorKind == TranscriptionErrorKind.timeout ||
                _errorKind == TranscriptionErrorKind.emptyResult ||
                _errorKind == TranscriptionErrorKind.cancelled ||
                _errorKind == TranscriptionErrorKind.providerFailed);
        final canOptInCloud = _recordedFilePath != null &&
            !isLocal &&
            InferenceService.instance.hasCloudConsent &&
            FirebaseRuntimeConfig.isFirebaseReady;

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  isCloud
                      ? Icons.cloud_done_outlined
                      : isLocal
                          ? Icons.verified_outlined
                          : Icons.mic_none_rounded,
                  size: 17,
                  color: isCloud
                      ? MarginColors.sky
                      : isLocal
                          ? MarginColors.mint
                          : MarginColors.lavender,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    headerTitle,
                    style: MarginTypography.bodySmall.copyWith(
                      color: MarginColors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              _transcriptionNotice ?? 'Review the transcript before saving.',
              style: MarginTypography.micro,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _transcriptController,
              maxLines: 6,
              minLines: 4,
              onChanged: (_) => setState(() {}),
              style: MarginTypography.bodyMedium.copyWith(
                color: MarginColors.textPrimary,
                height: 1.6,
              ),
              decoration: const InputDecoration(
                hintText:
                    'Type what you said, or leave this empty to keep the audio only.',
              ),
            ),
            const SizedBox(height: 8),
            Text(
              hasTranscript
                  ? 'This text is what will appear in your journal.'
                  : _recordedFilePath != null
                      ? 'No transcript yet. The audio recording is preserved.'
                      : 'No audio recording was returned.',
              style: MarginTypography.micro,
            ),
            if (_errorMessage != null && !needsModelDownload) ...[
              const SizedBox(height: 8),
              Text(
                _errorMessage!,
                style: MarginTypography.micro.copyWith(
                  color: MarginColors.error,
                ),
              ),
            ],
            if (needsModelDownload || canRetryLocal || canOptInCloud) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (needsModelDownload)
                    FilledButton.tonalIcon(
                      onPressed: _downloadModelAndTranscribe,
                      icon: const Icon(Icons.download_outlined, size: 16),
                      label: const Text('Download model (~75 MB) & Transcribe'),
                    ),
                  if (canRetryLocal)
                    OutlinedButton.icon(
                      onPressed: _transcribeRecordedAudio,
                      icon: const Icon(Icons.refresh_rounded, size: 16),
                      label: const Text('Retry transcription'),
                    ),
                  if (canOptInCloud)
                    OutlinedButton.icon(
                      onPressed: _transcribeWithCloud,
                      icon: const Icon(Icons.cloud_upload_outlined, size: 16),
                      label: const Text('Use Cloud AI instead'),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _handleCancel,
                    child: const Text('Discard'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    onPressed: _confirmTranscript,
                    child: Text(
                      hasTranscript ? 'Use this transcript' : 'Save audio only',
                    ),
                  ),
                ),
              ],
            ),
          ],
        );
    }
  }
}

class _StatusPanel extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;
  final bool busy;
  final double? progressValue;
  final MarginNoticeTone tone;
  final List<Widget> actions;

  const _StatusPanel({
    required this.icon,
    required this.title,
    required this.description,
    this.busy = false,
    this.progressValue,
    this.tone = MarginNoticeTone.info,
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) {
    final color = switch (tone) {
      MarginNoticeTone.info => MarginColors.lavender,
      MarginNoticeTone.success => MarginColors.mint,
      MarginNoticeTone.warning => MarginColors.butter,
      MarginNoticeTone.error => MarginColors.error,
    };
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: color.withValues(alpha: 0.3)),
          ),
          child: Icon(icon, size: 21, color: color),
        ),
        const SizedBox(height: 14),
        Text(title, style: MarginTypography.headingSmall),
        const SizedBox(height: 6),
        Text(description, style: MarginTypography.bodySmall),
        if (busy) ...[
          const SizedBox(height: 16),
          LinearProgressIndicator(minHeight: 3, value: progressValue),
        ],
        if (actions.isNotEmpty) ...[
          const SizedBox(height: 18),
          Row(
            children: [
              for (var i = 0; i < actions.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(child: actions[i]),
              ],
            ],
          ),
        ],
      ],
    );
  }
}

class _WaveformPainter extends CustomPainter {
  final List<double> amplitudes;
  final bool isPaused;
  final bool reduceMotion;

  _WaveformPainter({
    required this.amplitudes,
    required this.isPaused,
    required this.reduceMotion,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final count = amplitudes.length;
    if (count == 0) return;

    const barWidth = 3.0;
    final spacing = (size.width - (count * barWidth)) / (count + 1);
    final midY = size.height / 2;

    for (var i = 0; i < count; i++) {
      final amp = isPaused || reduceMotion ? 0.1 : amplitudes[i];
      final barHeight = (size.height * 0.88 * amp).clamp(3.0, size.height);
      final left = spacing + i * (barWidth + spacing);
      final paint = Paint()
        ..color = isPaused
            ? MarginColors.textFaint.withValues(alpha: 0.5)
            : MarginColors.lavender.withValues(alpha: 0.35 + (amp * 0.6))
        ..style = PaintingStyle.fill;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(left + barWidth / 2, midY),
            width: barWidth,
            height: barHeight,
          ),
          const Radius.circular(2),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _WaveformPainter oldDelegate) => true;
}
