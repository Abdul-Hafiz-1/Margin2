import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:margin/core/ai/ai_exceptions.dart';
import 'package:margin/core/ai/analysis_schema_validator.dart';
import 'package:margin/core/ai/inference_gateway.dart';
import 'package:margin/core/ai/inference_provider.dart';
import 'package:margin/core/models/models.dart';
import 'package:margin/core/repositories/local/local_analysis_repository.dart';
import 'package:margin/core/repositories/local/local_blueprint_repository.dart';
import 'package:margin/core/repositories/local/local_journal_repository.dart';
import 'package:margin/core/repositories/local/local_sync_queue_repository.dart';
import 'package:margin/core/services/audio_capture_service.dart';
import 'package:margin/core/services/state_service.dart';
import 'package:margin/core/services/storage_migration.dart';
import 'package:margin/core/services/storage_service.dart';
import 'package:margin/core/services/sync_engine.dart';
import 'package:margin/core/services/workspace_service.dart';
import 'package:margin/shared/components/empty_state.dart';
import 'package:margin/shared/components/margin_mark.dart';
import 'package:margin/shared/components/voice_recorder.dart';

class _FailingKeyStore implements SecureKeyStore {
  @override
  Future<void> deleteKey(String keyName) async =>
      throw Exception('Keychain unavailable');

  @override
  Future<String?> readKey(String keyName) async =>
      throw Exception('Keychain unavailable');

  @override
  Future<void> writeKey(String keyName, String base64Value) async =>
      throw Exception('Keychain unavailable');
}

class _FakeInferenceProvider implements InferenceProvider {
  @override
  final ExecutionSource source;
  final bool available;
  final String? responseJson;

  _FakeInferenceProvider({
    required this.source,
    required this.available,
    this.responseJson,
  });

  @override
  String get providerId => 'fake_${source.name}';

  @override
  String get modelName => 'test-model-v1';

  @override
  Future<bool> isAvailable() async => available;

  @override
  Stream<InferenceProgressEvent> analyzeThought({
    required JournalEntry entry,
    required String analysisId,
    required int version,
    required bool consentGranted,
    DateTime? consentTimestamp,
    bool isBlueprint = false,
  }) async* {
    yield InferenceProgressEvent(
      status: source == ExecutionSource.local
          ? AnalysisStatus.analyzingLocally
          : AnalysisStatus.analyzingInCloud,
      message: 'Analysing...',
      progress: 0.5,
    );
    final result = AnalysisSchemaValidator.parseAndValidate(
      rawJson: responseJson!,
      analysisId: analysisId,
      sourceJournalId: entry.id,
      version: version,
      source: source,
      provider: providerId,
      model: modelName,
      consentGranted: consentGranted,
      consentTimestamp: consentTimestamp,
    );
    yield InferenceProgressEvent(
      status: AnalysisStatus.completedReviewNeeded,
      message: 'Done',
      progress: 1.0,
      result: result,
    );
  }

  @override
  Future<String> answerFollowUp({
    required JournalEntry entry,
    required String question,
  }) async => 'Follow-up answer for $question';
}

class _FakeRemoteSyncAdapter implements RemoteSyncAdapter {
  bool authenticated = true;
  bool shouldFail = false;
  RemoteWriteOutcome nextOutcome = RemoteWriteOutcome.applied;
  Map<String, dynamic>? conflictSnapshot;
  final Set<String> seenIdempotencyKeys = {};
  int pushCalls = 0;

  @override
  Future<bool> isAuthenticated() async => authenticated;

  @override
  Future<RemoteWriteResult> pushOperation(SyncOperation operation) async {
    pushCalls++;
    if (shouldFail) {
      throw Exception('Simulated network timeout');
    }
    if (seenIdempotencyKeys.contains(operation.idempotencyKey)) {
      return const RemoteWriteResult(RemoteWriteOutcome.idempotentDuplicate);
    }
    seenIdempotencyKeys.add(operation.idempotencyKey);
    return RemoteWriteResult(nextOutcome, remoteSnapshot: conflictSnapshot);
  }
}

class _FakePermissionChecker implements PermissionChecker {
  MicPermissionState nextState;
  _FakePermissionChecker(this.nextState);

  @override
  Future<MicPermissionState> checkMicrophonePermission() async => nextState;

  @override
  Future<MicPermissionState> requestMicrophonePermission() async => nextState;

  @override
  Future<bool> openSettings() async => true;
}

void main() {
  group('1. Security & Storage Failure Without Insecure Fallback', () {
    test('StorageService throws StorageSecurityException when secure storage fails', () async {
      final storage = StorageService.scoped();
      await expectLater(
        () => storage.initialize(inMemory: true, keyStore: _FailingKeyStore()),
        throwsA(isA<StorageSecurityException>()),
      );
      expect(storage.isInitialized, isFalse);
      expect(storage.lastSecurityError, isNotNull);
    });

    test(
      'StorageMigration migrates v1 journal, project, and task records to v2',
      () async {
        final tempDir = await Directory.systemTemp.createTemp(
          'margin_mig_test_',
        );
        Hive.init(tempDir.path);
        final key = Uint8List.fromList(List.generate(32, (i) => i + 1));
        final storage = StorageService.scoped();
        await storage.initialize(inMemory: true, overrideKey: key);

        // Simulate v1 legacy data without originalCapturedText or version
        await storage.settingsBox.put(StorageMigration.schemaVersionKey, 1);
        await storage.journalBox.put('legacy_j1', {
          'id': 'legacy_j1',
          'title': 'Legacy Note',
          'content': 'Original legacy thought',
          'createdAt': '2026-01-01T10:00:00.000',
          'updatedAt': '2026-01-01T10:00:00.000',
          'linkedProjectId': 'legacy_p1',
        });

        final newVersion = await StorageMigration.migrateIfNeeded(
          settingsBox: storage.settingsBox,
          journalBox: storage.journalBox,
          projectsBox: storage.projectsBox,
          tasksBox: storage.tasksBox,
        );

        expect(newVersion, StorageMigration.currentSchemaVersion);
        final migrated = (storage.journalBox.get('legacy_j1') as Map)
            .cast<String, dynamic>();
        expect(migrated['originalCapturedText'], 'Original legacy thought');
        expect(migrated['version'], 1);
        expect(migrated['linkedProjectIds'], ['legacy_p1']);

        await storage.close();
        await Hive.deleteFromDisk();
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      },
    );
  });

  group('2. AI Structured-Output Validation & Provider Routing', () {
    const validJson = '''
    {
      "titleSuggestion": "Launch Podcast",
      "summary": "Start a weekly design podcast.",
      "tags": ["Creator", "Audio"],
      "keyPoints": ["Buy USB mic", "Record pilot"],
      "detectedGoals": ["Publish 4 episodes"],
      "possibleProjects": [{"title": "Design Pod", "description": "Weekly show", "priority": "high"}],
      "suggestedTasks": [
        {"title": "Order mic", "description": "Dynamic USB mic", "priority": "high"},
        {"title": "Draft intro", "description": "30-second hook", "priority": "low"}
      ],
      "milestones": ["Pilot recorded"],
      "assumptions": ["1 hour/week available"],
      "risks": ["Audio echo in room"],
      "clarifyingQuestions": ["Solo or co-hosted?"],
      "proposedNextAction": "Outline episode 1",
      "confidence": 0.91
    }
    ''';

    test(
      'AnalysisSchemaValidator parses valid JSON and rejects malformed output',
      () {
        final parsed = AnalysisSchemaValidator.parseAndValidate(
          rawJson: validJson,
          analysisId: 'a_1',
          sourceJournalId: 'j_1',
          version: 1,
          source: ExecutionSource.cloud,
          provider: 'firebase_ai_google',
          model: 'gemini-2.5-flash',
          consentGranted: true,
        );
        expect(parsed.titleSuggestion, 'Launch Podcast');
        expect(parsed.suggestedTasks.length, 2);
        expect(parsed.metadata.confidence, 0.91);

        expect(
          () => AnalysisSchemaValidator.parseAndValidate(
            rawJson: '{"summary": "Missing title"}',
            analysisId: 'a_2',
            sourceJournalId: 'j_1',
            version: 1,
            source: ExecutionSource.cloud,
            provider: 'firebase_ai_google',
            model: 'gemini-2.5-flash',
            consentGranted: true,
          ),
          throwsA(isA<SchemaValidationException>()),
        );
      },
    );

    test('InferenceGateway enforces consent, offline queueing, and local/cloud routing', () async {
      final tempDir = await Directory.systemTemp.createTemp('margin_ai_test_');
      Hive.init(tempDir.path);
      final key = Uint8List.fromList(List.generate(32, (i) => i + 2));
      final storage = StorageService.scoped();
      await storage.initialize(inMemory: true, overrideKey: key);

      final entry = JournalEntry(
        id: 'j_route_1',
        title: 'Podcast Idea',
        content: 'Want to start a design podcast.',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      // Case A: Local unavailable, online, NO cloud consent -> waitingForConsent
      final gwNoConsent = InferenceGateway(
        localProvider: _FakeInferenceProvider(
          source: ExecutionSource.local,
          available: false,
        ),
        cloudProvider: _FakeInferenceProvider(
          source: ExecutionSource.cloud,
          available: true,
          responseJson: validJson,
        ),
        analysisRepository: LocalAnalysisRepository(storage),
        journalRepository: LocalJournalRepository(storage),
        isOnline: () async => true,
      );

      final noConsentEvents = await gwNoConsent
          .analyzeJournalEntry(
            entry: entry,
            preferLocal: true,
            cloudConsentGranted: false,
          )
          .toList();
      expect(noConsentEvents.last.status, AnalysisStatus.waitingForConsent);

      // Case B: Offline + local unavailable -> queuedOffline
      final gwOffline = InferenceGateway(
        localProvider: _FakeInferenceProvider(
          source: ExecutionSource.local,
          available: false,
        ),
        cloudProvider: _FakeInferenceProvider(
          source: ExecutionSource.cloud,
          available: true,
          responseJson: validJson,
        ),
        analysisRepository: LocalAnalysisRepository(storage),
        journalRepository: LocalJournalRepository(storage),
        isOnline: () async => false,
      );
      final offlineEvents = await gwOffline
          .analyzeJournalEntry(
            entry: entry,
            preferLocal: true,
            cloudConsentGranted: true,
          )
          .toList();
      expect(offlineEvents.last.status, AnalysisStatus.queuedOffline);

      // Case C: Online + Consent -> succeeds and persists AnalysisResult
      final consentedEvents = await gwNoConsent
          .analyzeJournalEntry(
            entry: entry,
            preferLocal: true,
            cloudConsentGranted: true,
          )
          .toList();
      expect(consentedEvents.last.status, AnalysisStatus.completedReviewNeeded);
      expect(consentedEvents.last.result?.suggestedTasks.length, 2);

      await storage.close();
      await Hive.deleteFromDisk();
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });
  });

  group('3. End-to-End Thought -> Analysis -> Approval -> Blueprint -> Bidirectional Links', () {
    test('Selected vs unselected tasks, bidirectional links, and immutable blueprint revisions', () async {
      final tempDir = await Directory.systemTemp.createTemp('margin_e2e_test_');
      Hive.init(tempDir.path);
      final key = Uint8List.fromList(List.generate(32, (i) => i + 3));
      final storage = StorageService.scoped();
      await storage.initialize(inMemory: true, overrideKey: key);

      WorkspaceService.instance.setCurrentRoleForTesting(WorkspaceRole.owner);
      final state = StateService.scoped();
      await state.initialize(storageService: storage);

      final entry = JournalEntry(
        id: 'j_e2e',
        title: 'Studio Setup',
        content: 'Need acoustic panels and a key light.',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      await state.addJournalEntry(entry);

      final analysis = AnalysisResult(
        id: 'anl_e2e',
        sourceJournalId: entry.id,
        version: 1,
        metadata: AIExecutionMetadata(
          analysisId: 'anl_e2e',
          source: ExecutionSource.cloud,
          provider: 'firebase_ai_google',
          model: 'gemini-2.5-flash',
          consentGranted: true,
          createdAt: DateTime.now(),
          status: AnalysisStatus.completedReviewNeeded,
        ),
        titleSuggestion: 'Desk Studio',
        summary: 'Upgrade lighting and acoustics.',
        suggestedTasks: [
          AnalysisProposal(
            id: 'p1',
            type: ProposalType.task,
            title: 'Mount key light',
            isSelected: true,
          ),
          AnalysisProposal(
            id: 'p2',
            type: ProposalType.task,
            title: 'Buy foam panels',
            isSelected: false, // unselected!
          ),
        ],
      );

      final project = await state.approveAnalysisProposals(
        entry: entry,
        analysis: analysis,
        projectName: 'Desk Studio',
        projectCategory: 'Creator',
        projectDescription: 'Upgrade lighting and acoustics.',
        priority: TaskPriority.high,
        selectedTasks: analysis.suggestedTasks,
        approvedDecisions: ['Use 45-degree soft key light'],
      );

      // Selected vs unselected task creation
      expect(state.tasks.length, 1);
      expect(state.tasks.first.title, 'Mount key light');
      expect(state.tasks.first.sourceJournalId, entry.id);
      expect(state.tasks.first.sourceAnalysisId, analysis.id);
      expect(state.tasks.first.projectId, project.id);

      // Bidirectional links
      expect(project.sourceJournalId, entry.id);
      expect(project.linkedJournalIds, contains(entry.id));
      final updatedEntry = state.journalEntries.firstWhere(
        (e) => e.id == entry.id,
      );
      expect(updatedEntry.linkedProjectId, project.id);
      expect(updatedEntry.linkedProjectIds, contains(project.id));
      expect(
        updatedEntry.originalCapturedText,
        'Need acoustic panels and a key light.',
      );

      // Blueprint approval persistence
      final bpRepo = LocalBlueprintRepository(storage);
      final bp1 = await state.approveBlueprintRevision(
        entry: updatedEntry,
        linkedProject: project,
        draftBlueprint: Blueprint(
          id: 'draft_1',
          projectId: project.id,
          sourceJournalId: entry.id,
          sourceAnalysisId: analysis.id,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
          objective: 'Updated studio objective',
          milestones: ['Lighting calibrated'],
          decisions: ['Use warm 3200K bulb'],
          approvedSections: {
            'objective': true,
            'scope': false,
            'milestones': true,
            'tasks': false,
            'risks': false,
            'assumptions': false,
            'resources': false,
            'decisions': true,
          },
        ),
      );
      expect(bp1.version, 1);
      final revisions = await bpRepo.getRevisionsForProject(project.id);
      expect(revisions.length, 1);
      final refreshedProject = state.projects.firstWhere(
        (p) => p.id == project.id,
      );
      expect(refreshedProject.description, 'Updated studio objective');
      expect(refreshedProject.nextMilestone, 'Lighting calibrated');

      await storage.close();
      await Hive.deleteFromDisk();
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });
  });

  group(
    '4. Offline Queue, Exponential Retry, Idempotency & Conflict Handling',
    () {
      test('SyncEngine handles retry backoff, idempotency, and remote conflict without overwriting', () async {
        final tempDir = await Directory.systemTemp.createTemp(
          'margin_sync_test_',
        );
        Hive.init(tempDir.path);
        final key = Uint8List.fromList(List.generate(32, (i) => i + 4));
        final storage = StorageService.scoped();
        await storage.initialize(inMemory: true, overrideKey: key);

        final queueRepo = LocalSyncQueueRepository(storage);
        final adapter = _FakeRemoteSyncAdapter();
        bool conflictCalled = false;

        final engine = SyncEngine(
          syncQueueRepository: queueRepo,
          remoteAdapter: adapter,
          connectivityChecker: () async => true,
          onRemoteConflictDetected: (_, _) async {
            conflictCalled = true;
          },
        );

        final op = SyncOperation(
          id: 'sync_retry_1',
          entityType: 'journal',
          entityId: 'j_1',
          action: 'update',
          payload: {'id': 'j_1', 'title': 'Draft'},
          entityVersion: 1,
          timestamp: DateTime(2026, 11, 26, 10, 0),
        );
        await queueRepo.enqueueOperation(op);

        // 1. Simulate transient failure -> exponential backoff scheduled
        adapter.shouldFail = true;
        await engine.processQueue(nowOverride: DateTime(2026, 11, 26, 10, 0));
        var pending = await queueRepo.getPendingOperations();
        expect(pending.length, 1);
        expect(pending.first.retryCount, 1);
        expect(pending.first.nextRetryAt, isNotNull);

        // 2. Before backoff window elapses, operation is skipped
        adapter.shouldFail = false;
        await engine.processQueue(
          nowOverride: DateTime(2026, 11, 26, 10, 0, 2),
        );
        expect(adapter.pushCalls, 1); // did not re-push early

        // 3. After backoff window, push succeeds with conflict callback
        adapter.nextOutcome = RemoteWriteOutcome.conflictRemoteNewer;
        adapter.conflictSnapshot = {'id': 'j_1', 'version': 3};
        await engine.processQueue(nowOverride: DateTime(2026, 11, 26, 10, 5));
        expect(conflictCalled, isTrue);
        expect(engine.conflictCount, 1);
        expect(await queueRepo.getPendingCount(), 0);
        final retained = storage.syncQueueBox.get(op.id) as Map;
        expect(retained['status'], 'conflict');
        expect((retained['payload'] as Map)['title'], op.payload['title']);
        await engine.processQueue(nowOverride: DateTime(2026, 11, 26, 11));
        expect(engine.state, SyncState.error);
        expect(engine.conflictCount, 1);

        await storage.close();
        await Hive.deleteFromDisk();
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });
    },
  );

  group('5. Role-Based Collaboration Permissions', () {
    test('Viewer cannot edit or invite; Member can edit but cannot invite; Owner can do both', () async {
      final ws = WorkspaceService.scoped();
      ws.initialize();

      ws.setCurrentRoleForTesting(WorkspaceRole.viewer);
      expect(
        () => ws.requireEditPermission(),
        throwsA(isA<PermissionDeniedException>()),
      );
      expect(
        () => ws.requireInvitePermission(),
        throwsA(isA<PermissionDeniedException>()),
      );

      ws.setCurrentRoleForTesting(WorkspaceRole.member);
      ws.requireEditPermission(); // allowed
      expect(
        () => ws.requireInvitePermission(),
        throwsA(isA<PermissionDeniedException>()),
      );

      ws.setCurrentRoleForTesting(WorkspaceRole.owner);
      ws.requireEditPermission();
      ws.requireInvitePermission();
      await expectLater(
        ws.inviteMember(
          email: 'teammate@margin.app',
          role: WorkspaceRole.member,
        ),
        throwsA(isA<StateError>()),
      );
      expect(ws.invitations, isEmpty);
    });
  });

  group('6. Widget Tests: Permissions Denied/Unavailable, Margo States & Accessibility', () {
    testWidgets('VoiceRecorderWidget shows permission denied state honestly', (
      tester,
    ) async {
      final audioService = AudioCaptureService(
        permissionChecker: _FakePermissionChecker(MicPermissionState.denied),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: VoiceRecorderWidget(
              audioService: audioService,
              onFinished: (_) {},
              onCancelled: () {},
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('Microphone access is off'), findsOneWidget);
      expect(find.text('Allow microphone'), findsOneWidget);
    });

    testWidgets(
      'VoiceRecorderWidget shows unsupported platform state honestly',
      (tester) async {
        final audioService = AudioCaptureService(
          permissionChecker: _FakePermissionChecker(
            MicPermissionState.unsupported,
          ),
        );
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: VoiceRecorderWidget(
                audioService: audioService,
                onFinished: (_) {},
                onCancelled: () {},
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.text('Recording is unavailable here'), findsOneWidget);
      },
    );

    testWidgets('MarginMark renders all states and respects reduced motion', (
      tester,
    ) async {
      for (final state in MarginState.values) {
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(disableAnimations: true),
              child: Scaffold(body: MarginMark(state: state)),
            ),
          ),
        );
        expect(find.byType(MarginMark), findsOneWidget);
      }
    });

    testWidgets('EmptyStateWidget renders clear action guidance', (
      tester,
    ) async {
      bool tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: EmptyStateWidget(
              type: EmptyStateType.emptyJournal,
              title: 'No thoughts yet',
              description: 'Capture an idea to turn it into action.',
              actionLabel: 'New Thought',
              onActionTap: () => tapped = true,
            ),
          ),
        ),
      );
      expect(find.text('No thoughts yet'), findsOneWidget);
      await tester.tap(find.text('New Thought'));
      expect(tapped, isTrue);
    });
  });
}
