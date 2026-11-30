import '../models/models.dart';

class InferenceProgressEvent {
  final AnalysisStatus status;
  final String message;
  final double? progress;
  final AnalysisResult? result;
  final Object? error;

  const InferenceProgressEvent({
    required this.status,
    required this.message,
    this.progress,
    this.result,
    this.error,
  });
}

abstract class InferenceProvider {
  ExecutionSource get source;
  String get providerId;
  String get modelName;

  Future<bool> isAvailable();

  Stream<InferenceProgressEvent> analyzeThought({
    required JournalEntry entry,
    required String analysisId,
    required int version,
    required bool consentGranted,
    DateTime? consentTimestamp,
    bool isBlueprint = false,
  });

  Future<String> answerFollowUp({
    required JournalEntry entry,
    required String question,
  });
}
