import 'dart:convert';
import 'package:firebase_ai/firebase_ai.dart';
import 'package:uuid/uuid.dart';
import '../models/models.dart';
import 'ai_exceptions.dart';

class AnalysisSchemaValidator {
  static const _uuid = Uuid();

  /// Structured JSON schema passed to Firebase AI Logic (Gemini).
  static Schema buildAnalysisResponseSchema() {
    return Schema.object(
      properties: {
        'titleSuggestion': Schema.string(
          description: 'Concise, clear title for the captured thought.',
        ),
        'summary': Schema.string(
          description: '2-3 sentence synthesis of the core idea or situation.',
        ),
        'tags': Schema.array(
          items: Schema.string(),
          description: '1 to 5 concise topic tags.',
        ),
        'keyPoints': Schema.array(
          items: Schema.string(),
          description: 'Key facts, constraints, or insights extracted.',
        ),
        'detectedGoals': Schema.array(
          items: Schema.string(),
          description: 'Implicit or explicit goals found in the thought.',
        ),
        'possibleProjects': Schema.array(
          items: Schema.object(
            properties: {
              'title': Schema.string(),
              'description': Schema.string(),
              'priority': Schema.enumString(
                enumValues: ['low', 'medium', 'high'],
              ),
            },
          ),
        ),
        'suggestedTasks': Schema.array(
          items: Schema.object(
            properties: {
              'title': Schema.string(),
              'description': Schema.string(),
              'priority': Schema.enumString(
                enumValues: ['low', 'medium', 'high'],
              ),
            },
          ),
        ),
        'milestones': Schema.array(
          items: Schema.string(),
          description: 'Concrete milestone checkpoints.',
        ),
        'assumptions': Schema.array(
          items: Schema.string(),
          description: 'Assumptions implied by the thought.',
        ),
        'risks': Schema.array(
          items: Schema.string(),
          description: 'Potential risks, blockers, or unknowns.',
        ),
        'clarifyingQuestions': Schema.array(
          items: Schema.string(),
          description: 'Helpful questions to sharpen the plan.',
        ),
        'proposedNextAction': Schema.string(
          description: 'Single concrete next action to start momentum.',
        ),
        'confidence': Schema.number(
          description: 'Confidence score from 0.0 to 1.0.',
        ),
      },
      optionalProperties: [
        'detectedGoals',
        'possibleProjects',
        'milestones',
        'assumptions',
        'risks',
        'clarifyingQuestions',
        'confidence',
      ],
    );
  }

  /// Validates raw JSON output from an AI provider in Dart before
  /// allowing it into application state or persistence.
  static AnalysisResult parseAndValidate({
    required String rawJson,
    required String analysisId,
    required String sourceJournalId,
    required int version,
    required ExecutionSource source,
    required String provider,
    required String model,
    required bool consentGranted,
    DateTime? consentTimestamp,
  }) {
    final Map<String, dynamic> decoded;
    try {
      final parsed = jsonDecode(_stripMarkdownCodeFence(rawJson));
      if (parsed is! Map<String, dynamic>) {
        throw SchemaValidationException(
          'Expected a JSON object at the root of analysis response.',
          rawPayload: rawJson,
        );
      }
      decoded = parsed;
    } on SchemaValidationException {
      rethrow;
    } catch (e) {
      throw SchemaValidationException(
        'AI response is not valid JSON.',
        rawPayload: rawJson,
        cause: e,
      );
    }

    final titleSuggestion = _requireNonEmptyString(
      decoded,
      'titleSuggestion',
      rawJson,
    );
    final summary = _requireNonEmptyString(decoded, 'summary', rawJson);
    final proposedNextAction = _optionalString(decoded, 'proposedNextAction') ??
        'Review proposed actions and select next steps.';

    final tags = _validateStringList(decoded['tags'], 'tags', rawJson);
    final keyPoints =
        _validateStringList(decoded['keyPoints'], 'keyPoints', rawJson);
    final detectedGoals =
        _validateStringList(decoded['detectedGoals'], 'detectedGoals', rawJson);
    final milestones =
        _validateStringList(decoded['milestones'], 'milestones', rawJson);
    final assumptions =
        _validateStringList(decoded['assumptions'], 'assumptions', rawJson);
    final risks = _validateStringList(decoded['risks'], 'risks', rawJson);
    final clarifyingQuestions = _validateStringList(
      decoded['clarifyingQuestions'],
      'clarifyingQuestions',
      rawJson,
    );

    final possibleProjects = _validateProposals(
      decoded['possibleProjects'],
      ProposalType.project,
      'possibleProjects',
      rawJson,
    );
    final suggestedTasks = _validateProposals(
      decoded['suggestedTasks'],
      ProposalType.task,
      'suggestedTasks',
      rawJson,
    );

    final rawConfidence = decoded['confidence'];
    double? confidence;
    if (rawConfidence != null) {
      if (rawConfidence is! num || rawConfidence < 0 || rawConfidence > 1) {
        throw SchemaValidationException(
          'Field "confidence" must be a number between 0.0 and 1.0.',
          rawPayload: rawJson,
        );
      }
      confidence = rawConfidence.toDouble();
    }

    return AnalysisResult(
      id: analysisId,
      sourceJournalId: sourceJournalId,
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
        confidence: confidence,
        status: AnalysisStatus.completedReviewNeeded,
      ),
      titleSuggestion: titleSuggestion,
      summary: summary,
      tags: tags,
      keyPoints: keyPoints,
      detectedGoals: detectedGoals,
      possibleProjects: possibleProjects,
      suggestedTasks: suggestedTasks,
      milestones: milestones,
      assumptions: assumptions,
      risks: risks,
      clarifyingQuestions: clarifyingQuestions,
      proposedNextAction: proposedNextAction,
    );
  }

  static String _stripMarkdownCodeFence(String input) {
    var trimmed = input.trim();
    if (trimmed.startsWith('```')) {
      final firstNewline = trimmed.indexOf('\n');
      if (firstNewline != -1) {
        trimmed = trimmed.substring(firstNewline + 1);
      }
      if (trimmed.endsWith('```')) {
        trimmed = trimmed.substring(0, trimmed.length - 3);
      }
    }
    return trimmed.trim();
  }

  static String _requireNonEmptyString(
    Map<String, dynamic> map,
    String key,
    String rawJson,
  ) {
    final val = map[key];
    if (val is! String || val.trim().isEmpty) {
      throw SchemaValidationException(
        'Required non-empty string field "$key" is missing or invalid.',
        rawPayload: rawJson,
      );
    }
    return val.trim();
  }

  static String? _optionalString(Map<String, dynamic> map, String key) {
    final val = map[key];
    if (val is String && val.trim().isNotEmpty) {
      return val.trim();
    }
    return null;
  }

  static List<String> _validateStringList(
    dynamic value,
    String fieldName,
    String rawJson,
  ) {
    if (value == null) return [];
    if (value is! List) {
      throw SchemaValidationException(
        'Field "$fieldName" must be a JSON array of strings.',
        rawPayload: rawJson,
      );
    }
    final result = <String>[];
    for (final item in value) {
      if (item is! String) {
        throw SchemaValidationException(
          'All elements in "$fieldName" must be strings.',
          rawPayload: rawJson,
        );
      }
      final trimmed = item.trim();
      if (trimmed.isNotEmpty) result.add(trimmed);
    }
    return result;
  }

  static List<AnalysisProposal> _validateProposals(
    dynamic value,
    ProposalType type,
    String fieldName,
    String rawJson,
  ) {
    if (value == null) return [];
    if (value is! List) {
      throw SchemaValidationException(
        'Field "$fieldName" must be a JSON array.',
        rawPayload: rawJson,
      );
    }
    final proposals = <AnalysisProposal>[];
    for (final item in value) {
      if (item is! Map) {
        throw SchemaValidationException(
          'Each item in "$fieldName" must be a JSON object.',
          rawPayload: rawJson,
        );
      }
      final map = item.cast<String, dynamic>();
      final title = map['title'];
      if (title is! String || title.trim().isEmpty) {
        throw SchemaValidationException(
          'Each proposal in "$fieldName" requires a non-empty "title".',
          rawPayload: rawJson,
        );
      }
      final description = (map['description'] as String?)?.trim() ?? '';
      final priority = TaskPriorityExtension.fromString(
        map['priority'] as String?,
      );
      proposals.add(
        AnalysisProposal(
          id: _uuid.v4(),
          type: type,
          title: title.trim(),
          description: description,
          priority: priority,
          isSelected: true,
        ),
      );
    }
    return proposals;
  }
}
