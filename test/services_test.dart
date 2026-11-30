import 'package:flutter_test/flutter_test.dart';
import 'package:margin/core/models/models.dart';
import 'package:margin/core/services/inference_service.dart';
import 'package:margin/core/services/state_service.dart';

void main() {
  group('InferenceService Configuration & Consent', () {
    test('InferenceService toggles preferLocal and cloudConsent honestly', () {
      final inference = InferenceService.instance;
      expect(inference.preferLocal, isTrue);
      expect(inference.hasCloudConsent, isFalse);

      inference.setCloudConsent(true);
      expect(inference.hasCloudConsent, isTrue);
      expect(inference.consentTimestamp, isNotNull);

      inference.setCloudConsent(false);
      expect(inference.hasCloudConsent, isFalse);
      expect(inference.consentTimestamp, isNull);
    });
  });

  group('StateService Clean Start & Mutations', () {
    test('Starts without fake sample data and persists mutations in memory', () async {
      final state = StateService.scoped();
      expect(state.projects, isEmpty);
      expect(state.tasks, isEmpty);
      expect(state.journalEntries, isEmpty);

      final entry = JournalEntry(
        id: 'test_entry_1',
        title: 'Test Note',
        content: 'Testing journal state',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      await state.addJournalEntry(entry);
      expect(state.journalEntries.length, 1);
      expect(state.journalEntries.first.originalCapturedText, 'Testing journal state');

      final task = TaskItem(
        id: 'task_1',
        title: 'Test Task',
      );
      await state.addTask(task);
      await state.toggleTaskCompletion('task_1');
      expect(state.tasks.first.isCompleted, isTrue);
    });
  });
}
