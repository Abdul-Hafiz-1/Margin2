import 'dart:async';
import 'package:uuid/uuid.dart';
import '../models/models.dart';
import '../repositories/analysis_repository.dart';
import '../repositories/journal_repository.dart';
import 'ai_exceptions.dart';
import 'inference_provider.dart';

typedef ConnectivityChecker = Future<bool> Function();

/// Routes analysis requests between LocalInferenceProvider and
/// CloudInferenceProvider, enforces explicit cloud consent, handles offline
/// queueing, validates structured outputs, and persists every AnalysisResult.
class InferenceGateway {
  final InferenceProvider localProvider;
  final InferenceProvider cloudProvider;
  final AnalysisRepository analysisRepository;
  final JournalRepository journalRepository;
  final ConnectivityChecker isOnline;
  final Uuid _uuid;

  InferenceGateway({
    required this.localProvider,
    required this.cloudProvider,
    required this.analysisRepository,
    required this.journalRepository,
    required this.isOnline,
    Uuid? uuid,
  }) : _uuid = uuid ?? const Uuid();

  /// Determines which provider can run right now without fabricating capability.
  Future<ExecutionSource?> resolveAvailableSource({
    required bool preferLocal,
    required bool cloudConsentGranted,
  }) async {
    if (preferLocal && await localProvider.isAvailable()) {
      return ExecutionSource.local;
    }
    if (await cloudProvider.isAvailable()) {
      return ExecutionSource.cloud;
    }
    if (!preferLocal && await localProvider.isAvailable()) {
      return ExecutionSource.local;
    }
    return null;
  }

  Stream<InferenceProgressEvent> analyzeJournalEntry({
    required JournalEntry entry,
    required bool preferLocal,
    required bool cloudConsentGranted,
    DateTime? consentTimestamp,
    bool isBlueprint = false,
    int retryCount = 0,
  }) async* {
    final existingRevisions =
        await analysisRepository.getAnalysesForJournal(entry.id);
    final nextVersion = existingRevisions.isEmpty
        ? 1
        : existingRevisions.first.version + 1;
    final analysisId = 'anl_${_uuid.v4()}';

    // 1. Check local provider first if preferred
    final localAvailable = preferLocal && await localProvider.isAvailable();
    if (localAvailable) {
      yield* _executeWithProvider(
        provider: localProvider,
        entry: entry,
        analysisId: analysisId,
        version: nextVersion,
        consentGranted: true,
        consentTimestamp: consentTimestamp ?? DateTime.now(),
        isBlueprint: isBlueprint,
        retryCount: retryCount,
      );
      return;
    }

    // 2. Otherwise route to cloud (requires connectivity + explicit consent)
    final online = await isOnline();
    if (!online) {
      final queued = _buildTerminalResult(
        analysisId: analysisId,
        entry: entry,
        version: nextVersion,
        source: ExecutionSource.cloud,
        provider: cloudProvider.providerId,
        model: cloudProvider.modelName,
        consentGranted: cloudConsentGranted,
        consentTimestamp: consentTimestamp,
        status: AnalysisStatus.queuedOffline,
        failureMessage:
            'Device is offline and no on-device model is available. Queued for cloud analysis.',
        retryCount: retryCount,
      );
      await analysisRepository.saveAnalysis(queued);
      await _attachAnalysisRevision(entry, queued.id);
      yield InferenceProgressEvent(
        status: AnalysisStatus.queuedOffline,
        message: queued.metadata.failureMessage!,
        result: queued,
        error: OfflineQueuedException(queued),
      );
      return;
    }

    if (!cloudConsentGranted) {
      final waiting = _buildTerminalResult(
        analysisId: analysisId,
        entry: entry,
        version: nextVersion,
        source: ExecutionSource.cloud,
        provider: cloudProvider.providerId,
        model: cloudProvider.modelName,
        consentGranted: false,
        status: AnalysisStatus.waitingForConsent,
        failureMessage:
            'On-device model is unavailable. Cloud AI requires your consent before sending this thought off-device.',
        retryCount: retryCount,
      );
      yield InferenceProgressEvent(
        status: AnalysisStatus.waitingForConsent,
        message: waiting.metadata.failureMessage!,
        result: waiting,
        error: const ConsentRequiredException(),
      );
      return;
    }

    yield* _executeWithProvider(
      provider: cloudProvider,
      entry: entry,
      analysisId: analysisId,
      version: nextVersion,
      consentGranted: cloudConsentGranted,
      consentTimestamp: consentTimestamp ?? DateTime.now(),
      isBlueprint: isBlueprint,
      retryCount: retryCount,
    );
  }

  Stream<InferenceProgressEvent> _executeWithProvider({
    required InferenceProvider provider,
    required JournalEntry entry,
    required String analysisId,
    required int version,
    required bool consentGranted,
    DateTime? consentTimestamp,
    required bool isBlueprint,
    required int retryCount,
  }) async* {
    try {
      await for (final event in provider.analyzeThought(
        entry: entry,
        analysisId: analysisId,
        version: version,
        consentGranted: consentGranted,
        consentTimestamp: consentTimestamp,
        isBlueprint: isBlueprint,
      )) {
        if (event.result != null &&
            event.status == AnalysisStatus.completedReviewNeeded) {
          await analysisRepository.saveAnalysis(event.result!);
          await _attachAnalysisRevision(entry, event.result!.id);
        }
        yield event;
      }
    } on SchemaValidationException catch (e) {
      final failed = _buildTerminalResult(
        analysisId: analysisId,
        entry: entry,
        version: version,
        source: provider.source,
        provider: provider.providerId,
        model: provider.modelName,
        consentGranted: consentGranted,
        consentTimestamp: consentTimestamp,
        status: AnalysisStatus.validationFailure,
        failureMessage: e.message,
        retryCount: retryCount,
      );
      await analysisRepository.saveAnalysis(failed);
      yield InferenceProgressEvent(
        status: AnalysisStatus.validationFailure,
        message: e.message,
        result: failed,
        error: e,
      );
    } on AIException catch (e) {
      final failed = _buildTerminalResult(
        analysisId: analysisId,
        entry: entry,
        version: version,
        source: provider.source,
        provider: provider.providerId,
        model: provider.modelName,
        consentGranted: consentGranted,
        consentTimestamp: consentTimestamp,
        status: AnalysisStatus.providerFailure,
        failureMessage: e.message,
        retryCount: retryCount,
      );
      await analysisRepository.saveAnalysis(failed);
      yield InferenceProgressEvent(
        status: AnalysisStatus.providerFailure,
        message: e.message,
        result: failed,
        error: e,
      );
    } catch (e) {
      final failed = _buildTerminalResult(
        analysisId: analysisId,
        entry: entry,
        version: version,
        source: provider.source,
        provider: provider.providerId,
        model: provider.modelName,
        consentGranted: consentGranted,
        consentTimestamp: consentTimestamp,
        status: AnalysisStatus.retryAvailable,
        failureMessage: 'Unexpected error during analysis: $e',
        retryCount: retryCount,
      );
      await analysisRepository.saveAnalysis(failed);
      yield InferenceProgressEvent(
        status: AnalysisStatus.retryAvailable,
        message: failed.metadata.failureMessage!,
        result: failed,
        error: e,
      );
    }
  }

  Future<void> _attachAnalysisRevision(
      JournalEntry entry, String analysisId) async {
    final revisions = List<String>.from(entry.analysisRevisions);
    if (!revisions.contains(analysisId)) {
      revisions.add(analysisId);
    }
    final updated = entry.copyWith(
      latestAnalysisId: analysisId,
      analysisRevisions: revisions,
      updatedAt: DateTime.now(),
    );
    await journalRepository.saveEntry(updated);
  }

  AnalysisResult _buildTerminalResult({
    required String analysisId,
    required JournalEntry entry,
    required int version,
    required ExecutionSource source,
    required String provider,
    required String model,
    required bool consentGranted,
    DateTime? consentTimestamp,
    required AnalysisStatus status,
    required String failureMessage,
    required int retryCount,
  }) {
    return AnalysisResult(
      id: analysisId,
      sourceJournalId: entry.id,
      version: version,
      metadata: AIExecutionMetadata(
        analysisId: analysisId,
        version: version,
        source: source,
        provider: provider,
        model: model,
        consentGranted: consentGranted,
        consentTimestamp: consentTimestamp,
        createdAt: DateTime.now(),
        failureMessage: failureMessage,
        retryCount: retryCount,
        status: status,
      ),
      titleSuggestion: entry.title,
      summary: '',
    );
  }

  Future<String> answerFollowUp({
    required JournalEntry entry,
    required String question,
    required bool preferLocal,
    required bool cloudConsentGranted,
  }) async {
    if (preferLocal && await localProvider.isAvailable()) {
      return localProvider.answerFollowUp(entry: entry, question: question);
    }
    if (!await isOnline()) {
      throw const ProviderExecutionException(
        ExecutionSource.cloud,
        'Offline — connect to the internet to ask Margo follow-up questions.',
      );
    }
    if (!cloudConsentGranted) {
      throw const ConsentRequiredException();
    }
    return cloudProvider.answerFollowUp(entry: entry, question: question);
  }
}
