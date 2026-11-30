import '../models/models.dart';

sealed class AIException implements Exception {
  final String message;
  final Object? cause;
  const AIException(this.message, {this.cause});

  @override
  String toString() => '$runtimeType: $message';
}

class ConsentRequiredException extends AIException {
  const ConsentRequiredException([
    super.message =
        'Cloud AI processing requires your explicit consent before text leaves this device.',
  ]);
}

class OfflineQueuedException extends AIException {
  final AnalysisResult queuedResult;
  const OfflineQueuedException(
    this.queuedResult, [
    super.message =
        'You are offline. Analysis has been queued and will run when connected.',
  ]);
}

class ProviderUnavailableException extends AIException {
  final ExecutionSource source;
  const ProviderUnavailableException(
    this.source,
    super.message, {
    super.cause,
  });
}

class SchemaValidationException extends AIException {
  final String rawPayload;
  const SchemaValidationException(
    super.message, {
    required this.rawPayload,
    super.cause,
  });
}

class ProviderExecutionException extends AIException {
  final ExecutionSource source;
  final bool retryable;
  const ProviderExecutionException(
    this.source,
    super.message, {
    this.retryable = true,
    super.cause,
  });
}
