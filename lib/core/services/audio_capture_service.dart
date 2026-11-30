import 'dart:async';
import 'dart:io';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:cross_file/cross_file.dart';
import 'package:firebase_ai/firebase_ai.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';
import 'package:uuid/uuid.dart';
import '../config/firebase_runtime_config.dart';
import '../models/models.dart';
import 'local_stt_bridge.dart';

enum MicPermissionState {
  unknown,
  granted,
  denied,
  permanentlyDenied,
  unsupported,
}

class VoiceCaptureResult {
  final String? audioFilePath;
  final int durationSeconds;
  final String transcript;
  final ExecutionSource? transcriptionSource;
  final String? transcriptionNotice;

  const VoiceCaptureResult({
    required this.audioFilePath,
    required this.durationSeconds,
    required this.transcript,
    this.transcriptionSource,
    this.transcriptionNotice,
  });
}

abstract class PermissionChecker {
  Future<MicPermissionState> checkMicrophonePermission();
  Future<MicPermissionState> requestMicrophonePermission();
  Future<bool> openSettings();
}

class DevicePermissionChecker implements PermissionChecker {
  @override
  Future<MicPermissionState> checkMicrophonePermission() async {
    if (kIsWeb) return MicPermissionState.unknown;
    if (Platform.isLinux) return MicPermissionState.granted;
    try {
      final status = await Permission.microphone.status;
      return _mapStatus(status);
    } catch (_) {
      return MicPermissionState.unsupported;
    }
  }

  @override
  Future<MicPermissionState> requestMicrophonePermission() async {
    if (kIsWeb) return MicPermissionState.granted;
    if (Platform.isLinux) return MicPermissionState.granted;
    try {
      final status = await Permission.microphone.request();
      return _mapStatus(status);
    } catch (_) {
      return MicPermissionState.unsupported;
    }
  }

  @override
  Future<bool> openSettings() => openAppSettings();

  MicPermissionState _mapStatus(PermissionStatus status) {
    if (status.isGranted || status.isLimited) {
      return MicPermissionState.granted;
    }
    if (status.isPermanentlyDenied || status.isRestricted) {
      return MicPermissionState.permanentlyDenied;
    }
    return MicPermissionState.denied;
  }
}

enum TranscriptionErrorKind {
  noRecording,
  localUnavailable,
  localModelNotDownloaded,
  firebaseNotConfigured,
  cloudConsentRequired,
  networkUnavailable,
  timeout,
  emptyResult,
  cancelled,
  providerFailed,
}

class TranscriptionException implements Exception {
  final TranscriptionErrorKind kind;
  final String message;
  final String? detail;

  const TranscriptionException(this.kind, this.message, {this.detail});

  @override
  String toString() => detail == null || detail!.isEmpty ? message : '$message ($detail)';
}

class LocalTranscriptionAvailability {
  final bool supported;
  final bool isCached;
  final String modelId;
  final int estimatedSizeMb;
  final bool hasWebGpu;
  final String reason;

  bool get isAvailable => supported && isCached;

  const LocalTranscriptionAvailability({
    required this.supported,
    this.isCached = false,
    this.modelId = 'onnx-community/whisper-tiny.en',
    this.estimatedSizeMb = 75,
    this.hasWebGpu = false,
    required this.reason,
  });
}

class TranscriptionOutcome {
  final String transcript;
  final ExecutionSource source;
  final String? deviceDetail;
  final String? localFallbackReason;

  const TranscriptionOutcome({
    required this.transcript,
    required this.source,
    this.deviceDetail,
    this.localFallbackReason,
  });
}

abstract class AudioTranscriptionProvider {
  ExecutionSource get source;
  Future<bool> isAvailable();
  Future<String> transcribeAudioFile(String filePath);
}

abstract class LocalAudioTranscriptionProvider
    implements AudioTranscriptionProvider {
  @override
  ExecutionSource get source => ExecutionSource.local;

  Future<LocalTranscriptionAvailability> checkAvailability();

  Future<void> prepareModel({
    void Function(LocalSttProgress progress)? onProgress,
  });

  Future<String> transcribeAudioFileWithProgress(
    String filePath, {
    void Function(LocalSttProgress progress)? onProgress,
  });

  void cancel();
}

/// Genuine browser-local Whisper Tiny English provider (via Web Worker +
/// WebGPU/WASM) on Web, and honest capability reporting on native platforms.
class DeviceLocalAudioTranscriptionProvider
    implements LocalAudioTranscriptionProvider {
  String? _lastDevice;

  String? get lastDevice => _lastDevice;

  @override
  ExecutionSource get source => ExecutionSource.local;

  @override
  Future<LocalTranscriptionAvailability> checkAvailability() async {
    final cap = await LocalSttBridge.checkCapability();
    return LocalTranscriptionAvailability(
      supported: cap.supported,
      isCached: cap.isCached,
      modelId: cap.modelId,
      estimatedSizeMb: cap.estimatedSizeMb,
      hasWebGpu: cap.hasWebGpu,
      reason: cap.reason,
    );
  }

  @override
  Future<bool> isAvailable() async => (await checkAvailability()).isAvailable;

  @override
  Future<void> prepareModel({
    void Function(LocalSttProgress progress)? onProgress,
  }) async {
    final cap = await checkAvailability();
    if (!cap.supported) {
      throw TranscriptionException(
        TranscriptionErrorKind.localUnavailable,
        cap.reason,
      );
    }
    try {
      await LocalSttBridge.prepareModel(onProgress: onProgress);
    } catch (e) {
      throw _mapBridgeError(e, defaultMessage: 'Could not download the offline Whisper model.');
    }
  }

  @override
  Future<String> transcribeAudioFile(String filePath) =>
      transcribeAudioFileWithProgress(filePath);

  @override
  Future<String> transcribeAudioFileWithProgress(
    String filePath, {
    void Function(LocalSttProgress progress)? onProgress,
  }) async {
    final cap = await checkAvailability();
    if (!cap.supported) {
      throw TranscriptionException(
        TranscriptionErrorKind.localUnavailable,
        cap.reason,
      );
    }
    if (!cap.isCached) {
      throw TranscriptionException(
        TranscriptionErrorKind.localModelNotDownloaded,
        cap.reason,
      );
    }
    try {
      final out = await LocalSttBridge.transcribeBlob(
        filePath,
        onProgress: onProgress,
      );
      _lastDevice = out.device;
      final trimmed = out.text.trim();
      if (trimmed.isEmpty) {
        throw const TranscriptionException(
          TranscriptionErrorKind.emptyResult,
          'No spoken words were detected in this recording.',
        );
      }
      return trimmed;
    } on TranscriptionException {
      rethrow;
    } catch (e) {
      throw _mapBridgeError(e, defaultMessage: 'On-device transcription failed.');
    }
  }

  @override
  void cancel() => LocalSttBridge.cancel();

  TranscriptionException _mapBridgeError(Object e, {required String defaultMessage}) {
    final text = '$e';
    if (text.contains('cancelled')) {
      return const TranscriptionException(
        TranscriptionErrorKind.cancelled,
        'Transcription was cancelled. Your recording is still preserved.',
      );
    }
    if (text.contains('no_recording') || text.contains('empty (0 bytes)')) {
      return const TranscriptionException(
        TranscriptionErrorKind.noRecording,
        'The recorded audio could not be read or was empty.',
      );
    }
    if (text.contains('download_failed') ||
        text.contains('fetch') ||
        text.contains('network') ||
        text.contains('offline')) {
      return const TranscriptionException(
        TranscriptionErrorKind.networkUnavailable,
        'Could not download the offline speech model. Check your internet connection for the one-time setup and retry.',
      );
    }
    if (text.contains('storage_full') || text.contains('QuotaExceeded')) {
      return const TranscriptionException(
        TranscriptionErrorKind.providerFailed,
        'Not enough browser storage space to cache the ~75 MB offline speech model.',
      );
    }
    return TranscriptionException(
      TranscriptionErrorKind.providerFailed,
      defaultMessage,
      detail: text,
    );
  }
}

/// Real cloud audio transcription using Firebase AI Logic multimodal input.
class CloudAudioTranscriptionProvider implements AudioTranscriptionProvider {
  final Future<List<ConnectivityResult>> Function() _connectivityChecker;
  final Duration timeout;

  CloudAudioTranscriptionProvider({
    Future<List<ConnectivityResult>> Function()? connectivityChecker,
    this.timeout = const Duration(seconds: 30),
  }) : _connectivityChecker =
            connectivityChecker ?? (() => Connectivity().checkConnectivity());

  @override
  ExecutionSource get source => ExecutionSource.cloud;

  @override
  Future<bool> isAvailable() async {
    return FirebaseRuntimeConfig.isFirebaseReady;
  }

  @override
  Future<String> transcribeAudioFile(String filePath) async {
    if (!await isAvailable()) {
      throw TranscriptionException(
        TranscriptionErrorKind.firebaseNotConfigured,
        'Cloud transcription is unavailable because Firebase AI Logic is not configured.',
        detail: FirebaseRuntimeConfig.initError,
      );
    }

    try {
      final connectivity = await _connectivityChecker();
      if (connectivity.isEmpty ||
          connectivity.every((c) => c == ConnectivityResult.none)) {
        throw const TranscriptionException(
          TranscriptionErrorKind.networkUnavailable,
          'No internet connection. Your recording is preserved locally and can be retried when online.',
        );
      }
    } catch (e) {
      if (e is TranscriptionException) rethrow;
    }

    final Uint8List bytes;
    try {
      if (kIsWeb) {
        // On Web, record_web returns a blob: URL; XFile reads it via browser fetch.
        bytes = await XFile(filePath).readAsBytes();
      } else {
        final file = File(filePath);
        if (!await file.exists()) {
          throw const TranscriptionException(
            TranscriptionErrorKind.noRecording,
            'The recorded audio file could not be found on this device.',
          );
        }
        bytes = await file.readAsBytes();
      }
    } catch (e) {
      if (e is TranscriptionException) rethrow;
      throw const TranscriptionException(
        TranscriptionErrorKind.noRecording,
        'Could not read the recorded audio bytes.',
      );
    }

    if (bytes.isEmpty) {
      throw const TranscriptionException(
        TranscriptionErrorKind.noRecording,
        'The recorded audio is empty (0 bytes).',
      );
    }

    final mimeType = inferAudioMimeType(filePath);
    final ai = FirebaseRuntimeConfig.useVertexAI
        ? FirebaseAI.agentPlatform()
        : FirebaseAI.googleAI();
    final model = ai.generativeModel(model: FirebaseRuntimeConfig.aiModel);

    try {
      final response = await model.generateContent([
        Content.multi([
          InlineDataPart(mimeType, bytes),
          TextPart(
            'Transcribe this English voice note accurately verbatim. '
            'Return only the spoken transcript without commentary.',
          ),
        ]),
      ]).timeout(timeout);

      final text = response.text?.trim();
      if (text == null || text.isEmpty) {
        throw const TranscriptionException(
          TranscriptionErrorKind.emptyResult,
          'No spoken words were detected in this recording.',
        );
      }
      return text;
    } on TranscriptionException {
      rethrow;
    } on TimeoutException {
      throw const TranscriptionException(
        TranscriptionErrorKind.timeout,
        'Cloud transcription timed out. Your recording is preserved; retry when the connection is stable.',
      );
    } on SocketException {
      throw const TranscriptionException(
        TranscriptionErrorKind.networkUnavailable,
        'Network connection failed while sending audio for transcription.',
      );
    } catch (e) {
      throw TranscriptionException(
        TranscriptionErrorKind.providerFailed,
        'Cloud transcription request failed.',
        detail: e.runtimeType.toString(),
      );
    }
  }

  static String inferAudioMimeType(String filePath) {
    if (kIsWeb) {
      if (filePath.endsWith('.ogg')) return 'audio/ogg';
      if (filePath.endsWith('.wav')) return 'audio/wav';
      return 'audio/webm';
    }
    final lower = filePath.toLowerCase();
    if (lower.endsWith('.wav')) return 'audio/wav';
    if (lower.endsWith('.webm')) return 'audio/webm';
    if (lower.endsWith('.ogg')) return 'audio/ogg';
    if (lower.endsWith('.mp3')) return 'audio/mpeg';
    return 'audio/mp4';
  }
}

class AudioCaptureService {
  final PermissionChecker permissionChecker;
  final LocalAudioTranscriptionProvider localTranscriptionProvider;
  final AudioTranscriptionProvider transcriptionProvider;
  final AudioRecorder _recorder;
  final Uuid _uuid;
  final Future<Directory> Function() _documentsDirectoryProvider;

  String? _currentFilePath;
  bool _isRecording = false;
  bool _isPaused = false;

  AudioCaptureService({
    PermissionChecker? permissionChecker,
    LocalAudioTranscriptionProvider? localTranscriptionProvider,
    AudioTranscriptionProvider? transcriptionProvider,
    AudioRecorder? recorder,
    Uuid? uuid,
    Future<Directory> Function()? documentsDirectoryProvider,
  })  : permissionChecker = permissionChecker ?? DevicePermissionChecker(),
        localTranscriptionProvider =
            localTranscriptionProvider ?? DeviceLocalAudioTranscriptionProvider(),
        transcriptionProvider =
            transcriptionProvider ?? CloudAudioTranscriptionProvider(),
        _recorder = recorder ?? AudioRecorder(),
        _uuid = uuid ?? const Uuid(),
        _documentsDirectoryProvider =
            documentsDirectoryProvider ?? getApplicationDocumentsDirectory;

  Future<TranscriptionOutcome> transcribeRecording(
    String? filePath, {
    bool hasCloudConsent = false,
    void Function(LocalSttProgress progress)? onProgress,
  }) async {
    if (filePath == null || filePath.trim().isEmpty) {
      throw const TranscriptionException(
        TranscriptionErrorKind.noRecording,
        'The recorder stopped without returning an audio file or browser recording.',
      );
    }

    final localStatus = await localTranscriptionProvider.checkAvailability();
    if (!localStatus.supported) {
      throw TranscriptionException(
        TranscriptionErrorKind.localUnavailable,
        localStatus.reason,
      );
    }
    if (!localStatus.isCached) {
      throw TranscriptionException(
        TranscriptionErrorKind.localModelNotDownloaded,
        localStatus.reason,
      );
    }

    final text = await localTranscriptionProvider.transcribeAudioFileWithProgress(
      filePath,
      onProgress: onProgress,
    );
    if (text.trim().isEmpty) {
      throw const TranscriptionException(
        TranscriptionErrorKind.emptyResult,
        'No spoken words were detected in this recording.',
      );
    }
    return TranscriptionOutcome(
      transcript: text.trim(),
      source: ExecutionSource.local,
    );
  }

  Future<TranscriptionOutcome> prepareAndTranscribeLocally(
    String? filePath, {
    void Function(LocalSttProgress progress)? onProgress,
  }) async {
    if (filePath == null || filePath.trim().isEmpty) {
      throw const TranscriptionException(
        TranscriptionErrorKind.noRecording,
        'The recorder stopped without returning an audio file or browser recording.',
      );
    }
    await localTranscriptionProvider.prepareModel(onProgress: onProgress);
    final text = await localTranscriptionProvider.transcribeAudioFileWithProgress(
      filePath,
      onProgress: onProgress,
    );
    if (text.trim().isEmpty) {
      throw const TranscriptionException(
        TranscriptionErrorKind.emptyResult,
        'No spoken words were detected in this recording.',
      );
    }
    return TranscriptionOutcome(
      transcript: text.trim(),
      source: ExecutionSource.local,
    );
  }

  Future<TranscriptionOutcome> transcribeWithCloud(
    String? filePath, {
    required bool hasCloudConsent,
  }) async {
    if (filePath == null || filePath.trim().isEmpty) {
      throw const TranscriptionException(
        TranscriptionErrorKind.noRecording,
        'The recorder stopped without returning an audio file or browser recording.',
      );
    }
    final cloudAvailable = await transcriptionProvider.isAvailable();
    if (!cloudAvailable) {
      throw TranscriptionException(
        TranscriptionErrorKind.firebaseNotConfigured,
        'Cloud transcription is unavailable because Firebase AI Logic is not configured.',
        detail: FirebaseRuntimeConfig.initError,
      );
    }
    if (!hasCloudConsent && transcriptionProvider.source == ExecutionSource.cloud) {
      throw const TranscriptionException(
        TranscriptionErrorKind.cloudConsentRequired,
        'Cloud transcription requires your explicit consent before audio leaves this device.',
      );
    }
    final text = await transcriptionProvider.transcribeAudioFile(filePath);
    if (text.trim().isEmpty) {
      throw const TranscriptionException(
        TranscriptionErrorKind.emptyResult,
        'No spoken words were detected in this recording.',
      );
    }
    return TranscriptionOutcome(
      transcript: text.trim(),
      source: transcriptionProvider.source,
    );
  }

  void cancelLocalTranscription() => localTranscriptionProvider.cancel();

  bool get isRecording => _isRecording;
  bool get isPaused => _isPaused;
  String? get currentFilePath => _currentFilePath;

  Future<bool> hasRecorderHardware() async {
    try {
      return await _recorder.hasPermission();
    } catch (_) {
      return false;
    }
  }

  Future<MicPermissionState> checkPermission() =>
      permissionChecker.checkMicrophonePermission();

  Future<MicPermissionState> requestPermission() =>
      permissionChecker.requestMicrophonePermission();

  Stream<double> get amplitudeStream {
    return _recorder
        .onAmplitudeChanged(const Duration(milliseconds: 90))
        .map((amp) {
      // Normalize dBFS (-60..0) into 0.0..1.0
      final clamped = amp.current.clamp(-60.0, 0.0);
      return (clamped + 60.0) / 60.0;
    });
  }

  Future<String> startRecording() async {
    final perm = await permissionChecker.requestMicrophonePermission();
    if (perm != MicPermissionState.granted) {
      throw StateError('Microphone permission not granted ($perm).');
    }

    String targetPath;
    final AudioEncoder encoder;
    if (kIsWeb) {
      targetPath = 'margin_voice_${_uuid.v4()}.webm';
      encoder = AudioEncoder.opus;
    } else {
      final docsDir = await _documentsDirectoryProvider();
      final audioDir = Directory('${docsDir.path}${Platform.pathSeparator}margin_audio');
      if (!audioDir.existsSync()) {
        audioDir.createSync(recursive: true);
      }
      targetPath =
          '${audioDir.path}${Platform.pathSeparator}voice_${_uuid.v4()}.m4a';
      encoder = AudioEncoder.aacLc;
    }

    await _recorder.start(
      RecordConfig(
        encoder: encoder,
        bitRate: 128000,
        sampleRate: 44100,
      ),
      path: targetPath,
    );

    _currentFilePath = targetPath;
    _isRecording = true;
    _isPaused = false;
    return targetPath;
  }

  Future<void> pauseRecording() async {
    if (!_isRecording || _isPaused) return;
    await _recorder.pause();
    _isPaused = true;
  }

  Future<void> resumeRecording() async {
    if (!_isRecording || !_isPaused) return;
    await _recorder.resume();
    _isPaused = false;
  }

  Future<String?> stopRecording() async {
    if (!_isRecording) return _currentFilePath;
    final path = await _recorder.stop();
    _isRecording = false;
    _isPaused = false;
    _currentFilePath = path ?? _currentFilePath;
    return _currentFilePath;
  }

  Future<void> cancelRecording() async {
    try {
      if (_isRecording) {
        await _recorder.stop();
      }
    } catch (_) {}
    final path = _currentFilePath;
    _isRecording = false;
    _isPaused = false;
    _currentFilePath = null;
    if (path != null && !kIsWeb) {
      try {
        final f = File(path);
        if (await f.exists()) {
          await f.delete();
        }
      } catch (_) {}
    }
  }

  Future<void> dispose() async {
    await _recorder.dispose();
  }
}
