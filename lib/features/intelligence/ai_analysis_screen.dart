import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/ai/inference_provider.dart';
import '../../core/ai/local_llm_bridge.dart';
import '../../core/models/models.dart';
import '../../core/services/inference_service.dart';
import '../../theme/colors.dart';
import '../../theme/typography.dart';
import '../../theme/spacing.dart';
import '../../shared/components/margin_mark.dart';

class AIAnalysisScreen extends StatefulWidget {
  final JournalEntry entry;
  final ValueChanged<AnalysisResult> onAnalysisComplete;
  final VoidCallback onCancel;
  final bool forceCloud;

  const AIAnalysisScreen({
    super.key,
    required this.entry,
    required this.onAnalysisComplete,
    required this.onCancel,
    this.forceCloud = false,
  });

  @override
  State<AIAnalysisScreen> createState() => _AIAnalysisScreenState();
}

class _AIAnalysisScreenState extends State<AIAnalysisScreen> {
  AnalysisStatus _status = AnalysisStatus.analyzingInCloud;
  String _statusMessage = 'Preparing analysis...';
  double? _progress;
  String? _errorMessage;
  int _retryCount = 0;
  bool _needsLocalModelDownload = false;
  bool _downloadingLocalModel = false;
  bool _forceCloudOverride = false;
  StreamSubscription<InferenceProgressEvent>? _subscription;

  @override
  void initState() {
    super.initState();
    _forceCloudOverride = widget.forceCloud;
    _startAnalysis();
  }

  Future<void> _startAnalysis() async {
    _subscription?.cancel();
    setState(() {
      _errorMessage = null;
      _progress = null;
      _needsLocalModelDownload = false;
      _statusMessage = 'Checking available AI provider...';
    });

    if (!_forceCloudOverride) {
      final cap = await LocalLlmBridge.checkCapability();
      if (!mounted) return;
      if (cap.supported && !cap.isCached) {
        setState(() {
          _needsLocalModelDownload = true;
          _status = AnalysisStatus.waitingForConsent;
          _statusMessage =
              'MARGIN runs thought analysis on your device first (${cap.modelId}, ~${cap.estimatedSizeMb} MB one-time download).';
        });
        return;
      }
    }

    final stream = InferenceService.instance.analyzeEntry(
      widget.entry,
      retryCount: _retryCount,
      forceCloud: _forceCloudOverride,
    );

    _subscription = stream.listen(
      (event) {
        if (!mounted) return;
        setState(() {
          _status = event.status;
          _statusMessage = event.message;
          _progress = event.progress;
          if (event.error != null) {
            _errorMessage = event.message;
          }
        });

        if (event.status == AnalysisStatus.completedReviewNeeded &&
            event.result != null) {
          widget.onAnalysisComplete(event.result!);
        }
      },
      onError: (err) {
        if (!mounted) return;
        setState(() {
          _status = AnalysisStatus.providerFailure;
          _errorMessage = err.toString();
          _statusMessage = 'Analysis could not complete.';
        });
      },
    );
  }

  void _grantConsentAndRetry() {
    InferenceService.instance.setCloudConsent(true);
    _forceCloudOverride = true;
    _retryCount++;
    _startAnalysis();
  }

  Future<void> _downloadLocalAndAnalyze() async {
    setState(() {
      _downloadingLocalModel = true;
      _needsLocalModelDownload = false;
      _status = AnalysisStatus.analyzingLocally;
      _progress = null;
      _statusMessage = 'Downloading local AI model (SmolLM2-360M, ~220 MB)...';
    });
    try {
      await LocalLlmBridge.prepareModel(
        onProgress: (p) {
          if (!mounted) return;
          setState(() {
            _progress = p.percent != null ? (p.percent! / 100.0).clamp(0.0, 1.0) : null;
            _statusMessage = p.percent != null
                ? 'Downloading local AI model (${p.percent!.toStringAsFixed(0)}%)...'
                : (p.detail ?? 'Loading local AI model...');
          });
        },
      );
      await InferenceService.instance.refreshCapabilities();
      if (!mounted) return;
      setState(() => _downloadingLocalModel = false);
      await _startAnalysis();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _downloadingLocalModel = false;
        _status = AnalysisStatus.providerFailure;
        _errorMessage = '$e';
        _statusMessage = 'Could not download the local AI model.';
      });
    }
  }

  void _retry() {
    _retryCount++;
    _startAnalysis();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  MarginState _markStateForStatus() {
    switch (_status) {
      case AnalysisStatus.analyzingLocally:
      case AnalysisStatus.analyzingInCloud:
      case AnalysisStatus.streaming:
        return MarginState.processing;
      case AnalysisStatus.completedReviewNeeded:
      case AnalysisStatus.approved:
        return MarginState.ideaFound;
      case AnalysisStatus.waitingForConsent:
      case AnalysisStatus.queuedOffline:
        return MarginState.thinking;
      case AnalysisStatus.validationFailure:
      case AnalysisStatus.providerFailure:
      case AnalysisStatus.retryAvailable:
        return MarginState.error;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isProcessing = _status == AnalysisStatus.analyzingLocally ||
        _status == AnalysisStatus.analyzingInCloud ||
        _status == AnalysisStatus.streaming;

    return Scaffold(
      backgroundColor: MarginColors.background,
      appBar: AppBar(
        backgroundColor: MarginColors.background,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          tooltip: 'Cancel analysis',
          onPressed: widget.onCancel,
        ),
        title: Text('Analysis', style: MarginTypography.headingMedium),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Spacer(flex: 2),
                  MarginMark(
                    state: _markStateForStatus(),
                    isProcessing: isProcessing,
                    progress: _progress,
                    size: 96,
                  ),
                  const SizedBox(height: 32),
                  Text(
                    _headlineForStatus(),
                    textAlign: TextAlign.center,
                    style: MarginTypography.displayMedium,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _statusMessage,
                    textAlign: TextAlign.center,
                    style: MarginTypography.bodyMedium.copyWith(
                      color: _errorMessage != null
                          ? MarginColors.peach
                          : MarginColors.textSecondary,
                    ),
                  ),
                  if (isProcessing) ...[
                    const SizedBox(height: 24),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: _progress,
                        minHeight: 6,
                        backgroundColor: MarginColors.elevated,
                        color: MarginColors.lavender,
                      ),
                    ),
                  ],
                  if (_needsLocalModelDownload && !_downloadingLocalModel) ...[
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _downloadLocalAndAnalyze,
                        icon: const Icon(Icons.download_outlined, size: 18),
                        label: const Text('Download local AI (~220 MB) & Analyse'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: MarginColors.lavender,
                          foregroundColor: MarginColors.textOnAccent,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _grantConsentAndRetry,
                        icon: const Icon(Icons.cloud_upload_outlined, size: 18),
                        label: const Text('Send to Cloud AI instead'),
                      ),
                    ),
                  ] else if (_status == AnalysisStatus.waitingForConsent) ...[
                    const SizedBox(height: 24),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: MarginColors.surface,
                        borderRadius: MarginRadii.cardRadius,
                        border: Border.all(color: MarginColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.privacy_tip_outlined,
                                  size: 18, color: MarginColors.lavender),
                              const SizedBox(width: 8),
                              Text(
                                'Cloud Processing Disclosure',
                                style: MarginTypography.headingSmall,
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'An on-device model is not available on this platform. Continuing sends this journal entry to Firebase AI Logic (Cloud) to extract structured proposals.',
                            style: MarginTypography.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _grantConsentAndRetry,
                        icon: const Icon(Icons.cloud_upload_outlined, size: 18),
                        label: const Text('Allow Cloud Analysis & Continue'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: MarginColors.lavender,
                          foregroundColor: MarginColors.background,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                      ),
                    ),
                  ],
                  if (_status == AnalysisStatus.providerFailure ||
                      _status == AnalysisStatus.validationFailure ||
                      _status == AnalysisStatus.retryAvailable) ...[
                    const SizedBox(height: 24),
                    ElevatedButton.icon(
                      onPressed: _retry,
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: const Text('Retry Analysis'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: MarginColors.lavender,
                        foregroundColor: MarginColors.background,
                      ),
                    ),
                  ],
                  const Spacer(flex: 2),
                  OutlinedButton(
                    onPressed: widget.onCancel,
                    child: Text(
                      _status == AnalysisStatus.queuedOffline
                          ? 'Back to Journal'
                          : 'Cancel',
                    ),
                  ),
                  const SizedBox(height: 32),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _headlineForStatus() {
    if (_needsLocalModelDownload) {
      return 'Local AI Model';
    }
    switch (_status) {
      case AnalysisStatus.waitingForConsent:
        return 'Cloud AI Consent';
      case AnalysisStatus.queuedOffline:
        return 'Queued Offline';
      case AnalysisStatus.validationFailure:
        return 'Invalid AI Output';
      case AnalysisStatus.providerFailure:
      case AnalysisStatus.retryAvailable:
        return 'Analysis Paused';
      case AnalysisStatus.analyzingLocally:
        return 'Analysing On-Device';
      default:
        return 'Synthesizing Thought';
    }
  }
}
