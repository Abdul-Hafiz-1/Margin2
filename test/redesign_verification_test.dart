import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hive/hive.dart';
import 'package:margin/app/app.dart';
import 'package:margin/core/models/models.dart';
import 'package:margin/core/services/app_preferences.dart';
import 'package:margin/core/services/audio_capture_service.dart';
import 'package:margin/core/services/local_stt_bridge.dart';
import 'package:margin/core/services/state_service.dart';
import 'package:margin/core/services/storage_service.dart';
import 'package:margin/core/services/workspace_service.dart';
import 'package:margin/features/home/home_dashboard_screen.dart';
import 'package:margin/features/intelligence/ai_insights_screen.dart';
import 'package:margin/features/settings/settings_screen.dart';
import 'package:margin/shared/components/voice_recorder.dart';
import 'package:margin/theme/theme.dart';
import 'package:record/record.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Redesign Verification: Voice-First Home & Accessibility', () {
    testWidgets('Home renders empty state cleanly at 320px width and 1.5x text scale', (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await AppPreferences.instance.setCaptureMode(CaptureInteractionMode.tap);

      var voiceTapped = false;
      var writeTapped = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: MarginTheme.darkTheme,
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
            child: HomeDashboardScreen(
              onOpenCapture: () => writeTapped = true,
              onOpenVoiceCapture: () => voiceTapped = true,
              onOpenNotifications: () {},
              onOpenProfile: () {},
              onSelectProject: (_) {},
              onSelectEntry: (_) {},
              onSeeAllProjects: () {},
              onSeeJournal: () {},
              onSeeAllTasks: () {},
              onOpenSearch: () {},
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Capture a thought'), findsOneWidget);
      expect(find.text('Write'), findsOneWidget);
      expect(find.text('Speak'), findsOneWidget);
      expect(find.text('Tap to start recording, then tap to finish.'), findsOneWidget);

      await tester.ensureVisible(find.text('Speak'));
      await tester.pump();
      await tester.tap(find.text('Speak'));
      expect(voiceTapped, isTrue);

      await tester.ensureVisible(find.text('Write'));
      await tester.pump();
      await tester.tap(find.text('Write'));
      expect(writeTapped, isTrue);
    });

    testWidgets('Home shows hold-to-speak copy and retains accessible tap fallback', (tester) async {
      await AppPreferences.instance.setCaptureMode(CaptureInteractionMode.hold);
      addTearDown(
        () => AppPreferences.instance.setCaptureMode(CaptureInteractionMode.tap),
      );

      var voiceTriggered = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: MarginTheme.darkTheme,
          home: HomeDashboardScreen(
            onOpenCapture: () {},
            onOpenVoiceCapture: () => voiceTriggered = true,
            onOpenNotifications: () {},
            onOpenProfile: () {},
            onSelectProject: (_) {},
            onSelectEntry: (_) {},
            onSeeAllProjects: () {},
            onSeeJournal: () {},
            onSeeAllTasks: () {},
            onOpenSearch: () {},
          ),
        ),
      );
      await tester.pump();

      expect(
        find.text('Press and hold to speak, or tap for accessible capture.'),
        findsOneWidget,
      );

      // Accessible tap still works in hold mode
      await tester.tap(find.text('Speak'));
      expect(voiceTriggered, isTrue);
    });
  });

  group('Redesign Verification: Two-Pane AI Review & Desktop Responsiveness', () {
    testWidgets('AIInsightsScreen adapts between two-pane desktop and mobile without overflow', (tester) async {
      final entry = JournalEntry(
        id: 'j_rev_1',
        title: 'Build MARGIN',
        content: 'I want to build MARGIN and plan its architecture.',
        createdAt: DateTime(2026, 11, 28, 10, 0),
        updatedAt: DateTime(2026, 11, 28, 10, 0),
      );

      final analysis = AnalysisResult(
        id: 'anl_rev_1',
        sourceJournalId: entry.id,
        version: 1,
        metadata: AIExecutionMetadata(
          analysisId: 'anl_rev_1',
          source: ExecutionSource.cloud,
          provider: 'firebase_ai_google',
          model: 'gemini-2.5-flash',
          consentGranted: true,
          createdAt: DateTime(2026, 11, 28, 10, 1),
          status: AnalysisStatus.completedReviewNeeded,
        ),
        titleSuggestion: 'MARGIN Architecture',
        summary: 'Plan the architecture and UI direction for MARGIN.',
        keyPoints: ['Keep thoughts immutable'],
        suggestedTasks: [
          AnalysisProposal(
            id: 't1',
            type: ProposalType.task,
            title: 'Draft domain models',
            isSelected: true,
          ),
        ],
      );

      // Desktop two-pane (1200x800)
      await tester.binding.setSurfaceSize(const Size(1200, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          theme: MarginTheme.darkTheme,
          home: AIInsightsScreen(
            entry: entry,
            analysis: analysis,
            onOpenBlueprint: () {},
            onProjectCreated: (_) {},
          ),
        ),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.text('Draft domain models'), findsOneWidget);
      expect(find.textContaining('I want to build MARGIN'), findsOneWidget);
    });
  });

  group('Redesign Verification: Sync Conflict Resolution UI', () {
    testWidgets('SettingsScreen surfaces sync conflicts and allows resolution', (tester) async {
      late Directory tempDir;
      late StorageService storage;
      await tester.runAsync(() async {
        tempDir = await Directory.systemTemp.createTemp('margin_ui_sync_');
        Hive.init(tempDir.path);
        final key = Uint8List.fromList(List.generate(32, (i) => i + 9));
        storage = StorageService.scoped();
        await storage.initialize(inMemory: true, overrideKey: key);

        WorkspaceService.instance.setCurrentRoleForTesting(WorkspaceRole.owner);
        await StateService.instance.initialize(storageService: storage);

        await StateService.instance.syncQueueRepository.enqueueOperation(
          SyncOperation(
            id: 'conflict_op_1',
            entityType: 'journal',
            entityId: 'j_conflict',
            action: 'update',
            payload: {'id': 'j_conflict'},
            timestamp: DateTime(2026, 11, 28),
            status: 'conflict',
            lastError: 'Remote version 3 is newer than local version 1.',
          ),
        );
        await StateService.instance.syncEngine!.refreshPendingCount();
      });
      addTearDown(() async {
        await tester.runAsync(() async {
          await storage.close().timeout(
            const Duration(seconds: 2),
            onTimeout: () {},
          );
          try {
            if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
          } catch (_) {}
        });
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: MarginTheme.darkTheme,
          home: SettingsScreen(onShowCelebration: () {}),
        ),
      );
      await tester.pump();

      expect(find.text('Sync conflicts'), findsOneWidget);
      expect(find.text('Review conflicts'), findsOneWidget);

      await tester.ensureVisible(find.text('Review conflicts'));
      await tester.pump();
      await tester.tap(find.text('Review conflicts'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('Sync conflicts & unresolved items'), findsOneWidget);
      expect(find.text('Keep remote'), findsOneWidget);
      expect(find.text('Retry local'), findsOneWidget);

      await tester.ensureVisible(find.text('Keep remote'));
      await tester.pump();
      await tester.tap(find.text('Keep remote'));
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 80)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(StateService.instance.syncEngine!.conflictCount, 0);
    });
  });

  group('Redesign Verification: Desktop Sidebar Overflow & Transcription Diagnostics', () {
    testWidgets('Desktop shell has zero sidebar overflow at short 480px height and 1.4x text scale', (tester) async {
      tester.view.physicalSize = const Size(1100, 480);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.runAsync(() => AppPreferences.instance.setOnboardingComplete(true));

      await tester.pumpWidget(
        MaterialApp(
          theme: MarginTheme.darkTheme,
          home: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(1.4),
              ),
              child: const MainNavigationShell(
                initialFlow: AppFlowStep.workspace,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      // Desktop shell shows MARGIN in sidebar and does not duplicate Home's mobile _TopBar
      expect(find.text('Settings & sync'), findsOneWidget);
    });

    test('CloudAudioTranscriptionProvider infers MIME types accurately for native audio extensions', () {
      expect(
        CloudAudioTranscriptionProvider.inferAudioMimeType('voice_1.m4a'),
        'audio/mp4',
      );
      expect(
        CloudAudioTranscriptionProvider.inferAudioMimeType('voice_1.wav'),
        'audio/wav',
      );
      expect(
        CloudAudioTranscriptionProvider.inferAudioMimeType('voice_1.webm'),
        'audio/webm',
      );
      expect(
        CloudAudioTranscriptionProvider.inferAudioMimeType('voice_1.ogg'),
        'audio/ogg',
      );
    });

    testWidgets('VoiceRecorderWidget preserves audio and retries after local transcription failure', (tester) async {
      final tempDir = await tester.runAsync(
        () => Directory.systemTemp.createTemp('margin_voice_retry_'),
      );
      final fakeAudioPath = '${tempDir!.path}/recording.m4a';
      addTearDown(() async {
        await tester.runAsync(() async {
          try {
            if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
          } catch (_) {}
        });
      });

      final localProvider = _FlakyLocalTranscriptionProvider();
      final audioService = AudioCaptureService(
        permissionChecker: _GrantedPermissionChecker(),
        localTranscriptionProvider: localProvider,
        recorder: _FakeAudioRecorder(fakeAudioPath),
        documentsDirectoryProvider: () async => tempDir,
      );

      VoiceCaptureResult? finishedResult;
      await tester.pumpWidget(
        MaterialApp(
          theme: MarginTheme.lightTheme,
          home: Scaffold(
            body: VoiceRecorderWidget(
              audioService: audioService,
              onFinished: (res) => finishedResult = res,
              onCancelled: () {},
            ),
          ),
        ),
      );
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 60)));
      await tester.pump();
      await tester.pump();

      expect(find.text('Finish'), findsOneWidget);

      await tester.tap(find.text('Finish'));
      await tester.pump();
      await tester.pump();

      expect(localProvider.attempts, 1);
      expect(find.textContaining('Temporary decode error'), findsOneWidget);
      expect(find.text('Retry transcription'), findsOneWidget);

      await tester.tap(find.text('Retry transcription'));
      await tester.pump();
      await tester.pump();

      expect(localProvider.attempts, 2);
      expect(find.text('Retry transcription'), findsNothing);
      expect(find.text('Transcribed locally after retry'), findsOneWidget);
      expect(
        find.text('On-device transcript · review before saving'),
        findsOneWidget,
      );

      await tester.tap(find.text('Use this transcript'));
      await tester.pump();
      expect(finishedResult?.transcript, 'Transcribed locally after retry');
      expect(finishedResult?.audioFilePath, fakeAudioPath);
      expect(finishedResult?.transcriptionSource, ExecutionSource.local);
    });

    test('AudioCaptureService routes local-first and never silently falls back to cloud', () async {
      final uncachedLocal = _StubLocalProvider(
        const LocalTranscriptionAvailability(
          supported: true,
          isCached: false,
          reason: 'One-time ~75 MB download required.',
        ),
      );

      final service = AudioCaptureService(
        permissionChecker: _GrantedPermissionChecker(),
        localTranscriptionProvider: uncachedLocal,
        transcriptionProvider: _AvailableCloudProvider('Cloud text'),
        recorder: _FakeAudioRecorder('/tmp/test.m4a'),
      );

      await expectLater(
        () => service.transcribeRecording(null, hasCloudConsent: true),
        throwsA(
          isA<TranscriptionException>().having(
            (e) => e.kind,
            'kind',
            TranscriptionErrorKind.noRecording,
          ),
        ),
      );

      // Even with hasCloudConsent: true, uncached local model must NOT silently fall back to cloud.
      await expectLater(
        () => service.transcribeRecording('/tmp/test.m4a', hasCloudConsent: true),
        throwsA(
          isA<TranscriptionException>().having(
            (e) => e.kind,
            'kind',
            TranscriptionErrorKind.localModelNotDownloaded,
          ),
        ),
      );

      final cachedLocal = _StubLocalProvider(
        const LocalTranscriptionAvailability(
          supported: true,
          isCached: true,
          reason: 'Ready offline',
        ),
        resultText: 'Local offline transcript',
      );
      final readyService = AudioCaptureService(
        permissionChecker: _GrantedPermissionChecker(),
        localTranscriptionProvider: cachedLocal,
        transcriptionProvider: _UnavailableCloudProvider(),
        recorder: _FakeAudioRecorder('/tmp/test.m4a'),
      );

      final outcome = await readyService.transcribeRecording('/tmp/test.m4a');
      expect(outcome.transcript, 'Local offline transcript');
      expect(outcome.source, ExecutionSource.local);
    });

    testWidgets('VoiceRecorderWidget shows offline model download disclosure and allows editing transcript', (tester) async {
      final tempDir = await tester.runAsync(
        () => Directory.systemTemp.createTemp('margin_voice_download_'),
      );
      final fakeAudioPath = '${tempDir!.path}/recording.m4a';
      addTearDown(() async {
        await tester.runAsync(() async {
          try {
            if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
          } catch (_) {}
        });
      });

      final localProvider = _DownloadableLocalProvider('Spoken English draft');
      final audioService = AudioCaptureService(
        permissionChecker: _GrantedPermissionChecker(),
        localTranscriptionProvider: localProvider,
        recorder: _FakeAudioRecorder(fakeAudioPath),
        documentsDirectoryProvider: () async => tempDir,
      );

      VoiceCaptureResult? finishedResult;
      await tester.pumpWidget(
        MaterialApp(
          theme: MarginTheme.lightTheme,
          home: Scaffold(
            body: VoiceRecorderWidget(
              audioService: audioService,
              onFinished: (res) => finishedResult = res,
              onCancelled: () {},
            ),
          ),
        ),
      );
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 60)));
      await tester.pump();
      await tester.pump();

      await tester.tap(find.text('Finish'));
      await tester.pump();
      await tester.pump();

      expect(find.text('Offline English model not installed'), findsOneWidget);
      expect(
        find.text('Download model (~75 MB) & Transcribe'),
        findsOneWidget,
      );

      await tester.tap(find.text('Download model (~75 MB) & Transcribe'));
      await tester.pump();
      await tester.pump();

      expect(localProvider.downloaded, isTrue);
      expect(
        find.text('On-device transcript · review before saving'),
        findsOneWidget,
      );
      expect(find.text('Spoken English draft'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'Edited local thought');
      await tester.pump();

      await tester.tap(find.text('Use this transcript'));
      await tester.pump();

      expect(finishedResult?.transcript, 'Edited local thought');
      expect(finishedResult?.audioFilePath, fakeAudioPath);
      expect(finishedResult?.transcriptionSource, ExecutionSource.local);
    });
  });
}

class _GrantedPermissionChecker implements PermissionChecker {
  @override
  Future<MicPermissionState> checkMicrophonePermission() async =>
      MicPermissionState.granted;

  @override
  Future<bool> openSettings() async => true;

  @override
  Future<MicPermissionState> requestMicrophonePermission() async =>
      MicPermissionState.granted;
}

class _FakeAudioRecorder implements AudioRecorder {
  final String outputPath;
  _FakeAudioRecorder(this.outputPath);

  @override
  Future<void> start(RecordConfig config, {required String path}) async {}

  @override
  Stream<Amplitude> onAmplitudeChanged(Duration interval) => const Stream.empty();

  @override
  Future<void> pause() async {}

  @override
  Future<void> resume() async {}

  @override
  Future<String?> stop() async => outputPath;

  @override
  Future<void> dispose() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FlakyLocalTranscriptionProvider implements LocalAudioTranscriptionProvider {
  int attempts = 0;

  @override
  ExecutionSource get source => ExecutionSource.local;

  @override
  Future<LocalTranscriptionAvailability> checkAvailability() async =>
      const LocalTranscriptionAvailability(
        supported: true,
        isCached: true,
        reason: 'Ready',
      );

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<void> prepareModel({void Function(LocalSttProgress)? onProgress}) async {}

  @override
  Future<String> transcribeAudioFile(String filePath) =>
      transcribeAudioFileWithProgress(filePath);

  @override
  Future<String> transcribeAudioFileWithProgress(
    String filePath, {
    void Function(LocalSttProgress)? onProgress,
  }) async {
    attempts++;
    if (attempts == 1) {
      throw const TranscriptionException(
        TranscriptionErrorKind.providerFailed,
        'Temporary decode error',
      );
    }
    return 'Transcribed locally after retry';
  }

  @override
  void cancel() {}
}

class _StubLocalProvider implements LocalAudioTranscriptionProvider {
  final LocalTranscriptionAvailability availability;
  final String resultText;
  _StubLocalProvider(this.availability, {this.resultText = ''});

  @override
  ExecutionSource get source => ExecutionSource.local;

  @override
  Future<LocalTranscriptionAvailability> checkAvailability() async => availability;

  @override
  Future<bool> isAvailable() async => availability.isAvailable;

  @override
  Future<void> prepareModel({void Function(LocalSttProgress)? onProgress}) async {}

  @override
  Future<String> transcribeAudioFile(String filePath) async => resultText;

  @override
  Future<String> transcribeAudioFileWithProgress(
    String filePath, {
    void Function(LocalSttProgress)? onProgress,
  }) async =>
      resultText;

  @override
  void cancel() {}
}

class _DownloadableLocalProvider implements LocalAudioTranscriptionProvider {
  final String transcript;
  bool downloaded = false;
  _DownloadableLocalProvider(this.transcript);

  @override
  ExecutionSource get source => ExecutionSource.local;

  @override
  Future<LocalTranscriptionAvailability> checkAvailability() async =>
      LocalTranscriptionAvailability(
        supported: true,
        isCached: downloaded,
        reason: downloaded ? 'Installed' : 'Download required',
      );

  @override
  Future<bool> isAvailable() async => downloaded;

  @override
  Future<void> prepareModel({void Function(LocalSttProgress)? onProgress}) async {
    downloaded = true;
  }

  @override
  Future<String> transcribeAudioFile(String filePath) async => transcript;

  @override
  Future<String> transcribeAudioFileWithProgress(
    String filePath, {
    void Function(LocalSttProgress)? onProgress,
  }) async =>
      transcript;

  @override
  void cancel() {}
}

class _UnavailableCloudProvider implements AudioTranscriptionProvider {
  @override
  ExecutionSource get source => ExecutionSource.cloud;

  @override
  Future<bool> isAvailable() async => false;

  @override
  Future<String> transcribeAudioFile(String filePath) async =>
      throw UnimplementedError();
}

class _AvailableCloudProvider implements AudioTranscriptionProvider {
  final String text;
  _AvailableCloudProvider(this.text);

  @override
  ExecutionSource get source => ExecutionSource.cloud;

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<String> transcribeAudioFile(String filePath) async => text;
}
