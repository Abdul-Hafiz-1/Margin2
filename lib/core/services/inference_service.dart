import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import '../ai/cloud_inference_provider.dart';
import '../ai/inference_gateway.dart';
import '../ai/inference_provider.dart';
import '../ai/local_inference_provider.dart';
import '../config/firebase_runtime_config.dart';
import '../models/models.dart';
import '../repositories/local/local_analysis_repository.dart';
import '../repositories/local/local_journal_repository.dart';
import 'storage_service.dart';

enum AIConnectionState {
  localReady,
  cloudReady,
  hybridReady,
  offline,
  localUnavailableCloudFallback,
  waitingForPermission,
  unconfigured,
}

class InferenceService extends ChangeNotifier {
  static final InferenceService instance = InferenceService._internal();
  InferenceService._internal();

  InferenceGateway? _gateway;
  bool _preferLocal = true;
  bool _hasCloudConsent = false;
  DateTime? _consentTimestamp;
  bool _localSupported = false;
  bool _cloudConfigured = false;
  bool _isOnline = true;
  AnalysisStatus _activeStatus = AnalysisStatus.completedReviewNeeded;
  String? _lastError;

  bool get preferLocal => _preferLocal;
  bool get hasCloudConsent => _hasCloudConsent;
  DateTime? get consentTimestamp => _consentTimestamp;
  bool get localSupported => _localSupported;
  bool get cloudConfigured => _cloudConfigured;
  bool get isOnline => _isOnline;
  AnalysisStatus get activeStatus => _activeStatus;
  String? get lastError => _lastError;

  InferenceGateway get gateway {
    _gateway ??= _buildDefaultGateway();
    return _gateway!;
  }

  void configureGateway(InferenceGateway customGateway) {
    _gateway = customGateway;
    notifyListeners();
  }

  InferenceGateway _buildDefaultGateway() {
    return InferenceGateway(
      localProvider: LocalInferenceProvider(),
      cloudProvider: CloudInferenceProvider(),
      analysisRepository: LocalAnalysisRepository(StorageService.instance),
      journalRepository: LocalJournalRepository(StorageService.instance),
      isOnline: checkConnectivity,
    );
  }

  Future<bool> checkConnectivity() async {
    try {
      final results = await Connectivity().checkConnectivity();
      _isOnline = results.any((r) => r != ConnectivityResult.none);
      return _isOnline;
    } catch (_) {
      return _isOnline;
    }
  }

  Future<void> refreshCapabilities() async {
    _localSupported = await gateway.localProvider.isAvailable();
    _cloudConfigured = await gateway.cloudProvider.isAvailable();
    await checkConnectivity();
    notifyListeners();
  }

  AIConnectionState get connectionState {
    if (!_isOnline && !_localSupported) return AIConnectionState.offline;
    if (_localSupported && _cloudConfigured) {
      return AIConnectionState.hybridReady;
    }
    if (_localSupported) return AIConnectionState.localReady;
    if (!_cloudConfigured) return AIConnectionState.unconfigured;
    if (!_hasCloudConsent) return AIConnectionState.waitingForPermission;
    if (_preferLocal && !_localSupported) {
      return AIConnectionState.localUnavailableCloudFallback;
    }
    return AIConnectionState.cloudReady;
  }

  void setPreferLocal(bool value) {
    _preferLocal = value;
    notifyListeners();
  }

  void setCloudConsent(bool value) {
    _hasCloudConsent = value;
    _consentTimestamp = value ? DateTime.now() : null;
    notifyListeners();
  }

  String getConnectionStateLabel() {
    switch (connectionState) {
      case AIConnectionState.localReady:
        return 'On-device AI ready (Private & offline)';
      case AIConnectionState.cloudReady:
        return 'Cloud AI ready (${FirebaseRuntimeConfig.aiModel})';
      case AIConnectionState.hybridReady:
        return 'Hybrid AI ready (Local + Cloud)';
      case AIConnectionState.offline:
        return 'Offline — analyses will queue';
      case AIConnectionState.localUnavailableCloudFallback:
        return 'On-device model unavailable — Cloud AI with consent';
      case AIConnectionState.waitingForPermission:
        return 'Cloud AI requires consent';
      case AIConnectionState.unconfigured:
        return 'AI provider not configured';
    }
  }

  Stream<InferenceProgressEvent> analyzeEntry(
    JournalEntry entry, {
    bool isBlueprint = false,
    int retryCount = 0,
    bool forceCloud = false,
  }) async* {
    _lastError = null;
    await for (final event in gateway.analyzeJournalEntry(
      entry: entry,
      preferLocal: forceCloud ? false : _preferLocal,
      cloudConsentGranted: _hasCloudConsent,
      consentTimestamp: _consentTimestamp,
      isBlueprint: isBlueprint,
      retryCount: retryCount,
    )) {
      _activeStatus = event.status;
      if (event.error != null) {
        _lastError = event.message;
      }
      notifyListeners();
      yield event;
    }
  }

  /// Summarizes everything done inside a project or shared team space.
  Future<({String summary, bool isAiGenerated})> summarizeSpace({
    required String spaceName,
    required List<JournalEntry> journals,
    required List<TaskItem> tasks,
    required List<Decision> decisions,
  }) async {
    final openTasks = tasks.where((t) => !t.isCompleted).map((t) => t.title).toList();
    final doneTasks = tasks.where((t) => t.isCompleted).map((t) => t.title).toList();
    final decisionNotes =
        decisions.map((d) => '${d.title}: ${d.rationale}').toList();
    final journalNotes = journals
        .map((j) => '${j.title.isEmpty ? "Untitled" : j.title}: ${j.content}')
        .toList();

    final cloud = gateway.cloudProvider;
    if (_hasCloudConsent &&
        cloud is CloudInferenceProvider &&
        await cloud.isAvailable() &&
        await checkConnectivity()) {
      final aiSummary = await cloud.summarizeSpace(
        spaceName: spaceName,
        journalSummaries: journalNotes,
        openTasks: openTasks,
        completedTasks: doneTasks,
        decisions: decisionNotes,
      );
      return (summary: aiSummary, isAiGenerated: true);
    }

    final lines = <String>[
      'Space: $spaceName',
      '• Completed tasks: ${doneTasks.length}${doneTasks.isNotEmpty ? ' (${doneTasks.take(3).join(', ')})' : ''}',
      '• Open tasks: ${openTasks.length}${openTasks.isNotEmpty ? ' (${openTasks.take(3).join(', ')})' : ''}',
      '• Decisions recorded: ${decisions.length}',
      '• Linked thoughts: ${journals.length}',
    ];
    return (summary: lines.join('\n'), isAiGenerated: false);
  }

  Future<String> askFollowUp(JournalEntry entry, String question) {
    return gateway.answerFollowUp(
      entry: entry,
      question: question,
      preferLocal: _preferLocal,
      cloudConsentGranted: _hasCloudConsent,
    );
  }
}

extension StringExtension on String {
  String take(int n) {
    if (length <= n) return this;
    return '${substring(0, n)}...';
  }
}
