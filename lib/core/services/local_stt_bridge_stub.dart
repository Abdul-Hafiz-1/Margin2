import 'dart:async';

class LocalSttCapability {
  final bool supported;
  final String modelId;
  final int estimatedSizeMb;
  final bool isCached;
  final bool hasWebGpu;
  final String reason;

  const LocalSttCapability({
    required this.supported,
    this.modelId = 'onnx-community/whisper-tiny.en',
    this.estimatedSizeMb = 75,
    this.isCached = false,
    this.hasWebGpu = false,
    required this.reason,
  });
}

class LocalSttProgress {
  final String stage; // downloading | loading | decoding | transcribing
  final String? file;
  final int loadedBytes;
  final int totalBytes;
  final double? percent;
  final String? detail;

  const LocalSttProgress({
    required this.stage,
    this.file,
    this.loadedBytes = 0,
    this.totalBytes = 0,
    this.percent,
    this.detail,
  });
}

class LocalSttOutput {
  final String text;
  final String device; // webgpu | wasm | native

  const LocalSttOutput({required this.text, required this.device});
}

class LocalSttBridge {
  static Future<LocalSttCapability> checkCapability() async {
    return const LocalSttCapability(
      supported: false,
      isCached: false,
      reason:
          'No offline English speech model is bundled for recorded audio files on this platform.',
    );
  }

  static Future<void> prepareModel({
    void Function(LocalSttProgress progress)? onProgress,
  }) {
    return Future.error(
      StateError('On-device recorded-audio transcription is unavailable on this platform.'),
    );
  }

  static Future<LocalSttOutput> transcribeBlob(
    String filePath, {
    void Function(LocalSttProgress progress)? onProgress,
  }) {
    return Future.error(
      StateError('On-device recorded-audio transcription is unavailable on this platform.'),
    );
  }

  static void cancel() {}
}
