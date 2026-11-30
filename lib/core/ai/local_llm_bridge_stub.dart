import 'dart:async';

class LocalLlmCapability {
  final bool supported;
  final String modelId;
  final int estimatedSizeMb;
  final bool isCached;
  final bool hasWebGpu;
  final String reason;

  const LocalLlmCapability({
    required this.supported,
    this.modelId = 'HuggingFaceTB/SmolLM2-360M-Instruct',
    this.estimatedSizeMb = 220,
    this.isCached = false,
    this.hasWebGpu = false,
    required this.reason,
  });
}

class LocalLlmProgress {
  final String stage;
  final int loadedBytes;
  final int totalBytes;
  final double? percent;
  final String? detail;

  const LocalLlmProgress({
    required this.stage,
    this.loadedBytes = 0,
    this.totalBytes = 0,
    this.percent,
    this.detail,
  });
}

class LocalLlmBridge {
  static Future<LocalLlmCapability> checkCapability() async {
    return const LocalLlmCapability(
      supported: false,
      reason: 'No local LLM model is bundled for this native platform.',
    );
  }

  static Future<void> prepareModel({
    void Function(LocalLlmProgress progress)? onProgress,
  }) =>
      Future.error(StateError('Local LLM unavailable on this platform.'));

  static Future<String> analyzeThought({
    required String title,
    required String content,
    required bool isBlueprint,
    void Function(LocalLlmProgress progress)? onProgress,
  }) =>
      Future.error(StateError('Local LLM unavailable on this platform.'));

  static Future<String> answerFollowUp({
    required String title,
    required String content,
    required String question,
  }) =>
      Future.error(StateError('Local LLM unavailable on this platform.'));

  static void cancel() {}
}
