import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../models/models.dart';
import 'ai_exceptions.dart';
import 'analysis_schema_validator.dart';
import 'inference_provider.dart';
import 'local_llm_bridge.dart';

/// On-device inference provider.
///
/// On Web, runs a moderate instruction model (`SmolLM2-135M-Instruct` q4)
/// in a background Web Worker (WebGPU with CPU WebAssembly fallback).
/// On Android, queries `com.margin.app/local_ai`.
/// Never fakes on-device AI with regex, keyword matching, or static templates.
class LocalInferenceProvider implements InferenceProvider {
  static const MethodChannel _channel = MethodChannel('com.margin.app/local_ai');

  @override
  ExecutionSource get source => ExecutionSource.local;

  @override
  String get providerId =>
      kIsWeb ? 'browser_smollm2_360m_q4' : 'native_on_device_llm';

  @override
  String get modelName =>
      kIsWeb ? 'HuggingFaceTB/SmolLM2-360M-Instruct' : 'gemini-nano-on-device';

  @override
  Future<bool> isAvailable() async {
    if (kIsWeb) {
      final cap = await LocalLlmBridge.checkCapability();
      return cap.supported && cap.isCached;
    }
    if (defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    try {
      final supported = await _channel.invokeMethod<bool>('isModelAvailable');
      return supported ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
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
    final available = await isAvailable();
    if (!available) {
      throw const ProviderUnavailableException(
        ExecutionSource.local,
        'No supported on-device LLM is available on this device/platform.',
      );
    }

    yield const InferenceProgressEvent(
      status: AnalysisStatus.analyzingLocally,
      message: 'Running on-device model...',
      progress: 0.25,
    );

    try {
      final String? rawJson;
      if (kIsWeb) {
        rawJson = await LocalLlmBridge.analyzeThought(
          title: entry.title,
          content: entry.content,
          isBlueprint: isBlueprint,
        );
      } else {
        rawJson = await _channel.invokeMethod<String>('analyzeThought', {
          'content': entry.content,
          'title': entry.title,
          'isBlueprint': isBlueprint,
        });
      }

      if (rawJson == null || rawJson.trim().isEmpty) {
        throw const ProviderExecutionException(
          ExecutionSource.local,
          'On-device model returned an empty response.',
        );
      }

      final result = AnalysisSchemaValidator.parseAndValidate(
        rawJson: rawJson,
        analysisId: analysisId,
        sourceJournalId: entry.id,
        version: version,
        source: ExecutionSource.local,
        provider: providerId,
        model: modelName,
        consentGranted: true,
        consentTimestamp: consentTimestamp ?? DateTime.now(),
      );

      yield InferenceProgressEvent(
        status: AnalysisStatus.completedReviewNeeded,
        message: 'Analysis complete — review proposed actions.',
        progress: 1.0,
        result: result,
      );
    } on AIException {
      rethrow;
    } catch (e) {
      throw ProviderExecutionException(
        ExecutionSource.local,
        'On-device inference failed: $e',
        cause: e,
      );
    }
  }

  @override
  Future<String> answerFollowUp({
    required JournalEntry entry,
    required String question,
  }) async {
    final available = await isAvailable();
    if (!available) {
      throw const ProviderUnavailableException(
        ExecutionSource.local,
        'On-device model unavailable for follow-up.',
      );
    }
    if (kIsWeb) {
      final answer = await LocalLlmBridge.answerFollowUp(
        title: entry.title,
        content: entry.content,
        question: question,
      );
      return answer.isEmpty ? 'No answer generated.' : answer;
    }
    final response = await _channel.invokeMethod<String>('answerFollowUp', {
      'content': entry.content,
      'question': question,
    });
    if (response == null || response.trim().isEmpty) {
      throw const ProviderExecutionException(
        ExecutionSource.local,
        'On-device model returned an empty follow-up response.',
      );
    }
    return response.trim();
  }
}
