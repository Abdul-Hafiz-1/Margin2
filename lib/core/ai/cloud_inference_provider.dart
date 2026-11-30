import 'dart:async';
import 'package:firebase_ai/firebase_ai.dart';
import '../config/firebase_runtime_config.dart';
import '../models/models.dart';
import 'ai_exceptions.dart';
import 'analysis_schema_validator.dart';
import 'inference_provider.dart';

/// Cloud inference provider backed by Firebase AI Logic (`firebase_ai`).
class CloudInferenceProvider implements InferenceProvider {
  final String _modelName;

  CloudInferenceProvider({String? modelName})
      : _modelName = modelName ?? FirebaseRuntimeConfig.aiModel;

  @override
  ExecutionSource get source => ExecutionSource.cloud;

  @override
  String get providerId => FirebaseRuntimeConfig.useVertexAI
      ? 'firebase_ai_vertex'
      : 'firebase_ai_google';

  @override
  String get modelName => _modelName;

  @override
  Future<bool> isAvailable() async {
    return FirebaseRuntimeConfig.isFirebaseReady;
  }

  GenerativeModel _createModel({bool structuredJson = true}) {
    final ai = FirebaseRuntimeConfig.useVertexAI
        ? FirebaseAI.agentPlatform()
        : FirebaseAI.googleAI();

    return ai.generativeModel(
      model: _modelName,
      generationConfig: structuredJson
          ? GenerationConfig(
              responseMimeType: 'application/json',
              responseSchema:
                  AnalysisSchemaValidator.buildAnalysisResponseSchema(),
              temperature: 0.3,
            )
          : GenerationConfig(temperature: 0.5),
      systemInstruction: Content.system(
        'You are the analytical assistant inside MARGIN, a thought-to-action workspace. '
        'Extract honest, concrete structure from the user\'s unstructured thought. '
        'Classify whether it is a journal reflection, a decision, a task, or a project. '
        'If it is a decision, evaluate whether it is sound, noting pros, risks, and tradeoffs in the summary. '
        'If it is a plan, procedure, document, or software build (e.g. Flutter, Reverse Engineer Anything), '
        'provide practical next steps and exact CLI commands where relevant. '
        'Never invent facts not implied by the thought. Return valid JSON matching the schema.',
      ),
    );
  }

  @override
  Stream<InferenceProgressEvent> analyzeThought({
    required JournalEntry entry,
    required String analysisId,
    required int version,
    required bool consentGranted,
    DateTime? consentTimestamp,
    bool isBlueprint = false,
  }) async* {
    if (!consentGranted) {
      throw const ConsentRequiredException();
    }

    if (!await isAvailable()) {
      throw ProviderUnavailableException(
        ExecutionSource.cloud,
        FirebaseRuntimeConfig.initError ??
            'Firebase AI Logic is not configured for this build.',
      );
    }

    yield const InferenceProgressEvent(
      status: AnalysisStatus.analyzingInCloud,
      message: 'Connecting to Firebase AI Logic...',
      progress: 0.15,
    );

    final model = _createModel(structuredJson: true);
    final promptText = _buildPrompt(entry, isBlueprint: isBlueprint);

    try {
      yield const InferenceProgressEvent(
        status: AnalysisStatus.streaming,
        message: 'Synthesizing structured proposals...',
        progress: 0.45,
      );

      final response = await model
          .generateContent([Content.text(promptText)])
          .timeout(const Duration(seconds: 25));

      final rawJson = response.text ?? '';
      if (rawJson.trim().isEmpty) {
        throw const ProviderExecutionException(
          ExecutionSource.cloud,
          'Cloud AI returned an empty response.',
        );
      }

      final result = AnalysisSchemaValidator.parseAndValidate(
        rawJson: rawJson,
        analysisId: analysisId,
        sourceJournalId: entry.id,
        version: version,
        source: ExecutionSource.cloud,
        provider: providerId,
        model: _modelName,
        consentGranted: consentGranted,
        consentTimestamp: consentTimestamp ?? DateTime.now(),
      );

      yield InferenceProgressEvent(
        status: AnalysisStatus.completedReviewNeeded,
        message: 'Analysis complete — review and approve actions.',
        progress: 1.0,
        result: result,
      );
    } on TimeoutException {
      throw const ProviderExecutionException(
        ExecutionSource.cloud,
        'Cloud AI request timed out after 30 seconds. Check your connection and retry.',
      );
    } on AIException {
      rethrow;
    } catch (e) {
      throw ProviderExecutionException(
        ExecutionSource.cloud,
        'Cloud AI request failed: $e',
        cause: e,
      );
    }
  }

  @override
  Future<String> answerFollowUp({
    required JournalEntry entry,
    required String question,
  }) async {
    if (!await isAvailable()) {
      throw ProviderUnavailableException(
        ExecutionSource.cloud,
        FirebaseRuntimeConfig.initError ??
            'Firebase AI Logic is not configured.',
      );
    }
    final model = _createModel(structuredJson: false);
    final prompt =
        'Context journal entry ("${entry.title}"):\n${entry.content}\n\nUser question: $question\n\nAnswer concisely and practically.';
    final response = await model
        .generateContent([Content.text(prompt)])
        .timeout(const Duration(seconds: 25));
    final text = response.text;
    if (text == null || text.trim().isEmpty) {
      throw const ProviderExecutionException(
        ExecutionSource.cloud,
        'Cloud AI returned an empty follow-up answer.',
      );
    }
    return text.trim();
  }

  /// Summarizes everything done inside a project or shared team space.
  Future<String> summarizeSpace({
    required String spaceName,
    required List<String> journalSummaries,
    required List<String> openTasks,
    required List<String> completedTasks,
    required List<String> decisions,
  }) async {
    if (!await isAvailable()) {
      throw ProviderUnavailableException(
        ExecutionSource.cloud,
        FirebaseRuntimeConfig.initError ??
            'Firebase AI Logic is not configured for this build.',
      );
    }

    final model = _createModel(structuredJson: false);
    final prompt = '''
Summarize what has been accomplished and what needs attention next in "$spaceName".
Be concise, practical, and grounded strictly in these workspace items:

Completed tasks (${completedTasks.length}):
${completedTasks.take(15).map((t) => '- $t').join('\n')}

Open tasks (${openTasks.length}):
${openTasks.take(15).map((t) => '- $t').join('\n')}

Decisions (${decisions.length}):
${decisions.take(10).map((d) => '- $d').join('\n')}

Thoughts / Notes (${journalSummaries.length}):
${journalSummaries.take(10).map((j) => '- $j').join('\n')}

Provide:
1. Gist of what is done so far
2. Key decisions & status
3. Recommended next steps
''';

    final response = await model
        .generateContent([Content.text(prompt)])
        .timeout(const Duration(seconds: 25));
    return response.text?.trim() ?? 'No summary generated.';
  }

  String _buildPrompt(JournalEntry entry, {required bool isBlueprint}) {
    final modeHint = isBlueprint
        ? 'Focus on strategic project architecture: clear goals, milestones, assumptions, risks, and concrete tasks.'
        : 'Extract clear summary, key points, possible projects, actionable tasks, assumptions, risks, and clarifying questions.';
    return '''
$modeHint

Journal Title: ${entry.title}
Thought Content:
${entry.content}
''';
  }
}
