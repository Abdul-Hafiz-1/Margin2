import 'package:hive/hive.dart';

/// Handles versioned local database migrations idempotently.
class StorageMigration {
  static const int currentSchemaVersion = 2;
  static const String schemaVersionKey = 'margin_schema_version';

  static Future<int> migrateIfNeeded({
    required Box settingsBox,
    required Box journalBox,
    required Box projectsBox,
    required Box tasksBox,
  }) async {
    final storedVersion = (settingsBox.get(schemaVersionKey) as num?)?.toInt() ?? 1;
    if (storedVersion >= currentSchemaVersion) {
      return storedVersion;
    }

    if (storedVersion < 2) {
      await _migrateV1ToV2(
        journalBox: journalBox,
        projectsBox: projectsBox,
        tasksBox: tasksBox,
      );
    }

    await settingsBox.put(schemaVersionKey, currentSchemaVersion);
    return currentSchemaVersion;
  }

  static Future<void> _migrateV1ToV2({
    required Box journalBox,
    required Box projectsBox,
    required Box tasksBox,
  }) async {
    // 1. Backfill immutable originalCapturedText, version, and linkedProjectIds on journal entries
    for (final key in journalBox.keys) {
      final raw = journalBox.get(key);
      if (raw is Map) {
        final map = Map<String, dynamic>.from(raw);
        bool changed = false;

        if (map['originalCapturedText'] == null) {
          map['originalCapturedText'] = map['originalTranscription'] ?? map['content'] ?? '';
          changed = true;
        }
        if (map['version'] == null) {
          map['version'] = 1;
          changed = true;
        }
        if (map['linkedProjectIds'] == null) {
          final linkedId = map['linkedProjectId'] as String?;
          map['linkedProjectIds'] = linkedId != null ? [linkedId] : <String>[];
          changed = true;
        }
        if (map['analysisRevisions'] == null) {
          map['analysisRevisions'] = <String>[];
          changed = true;
        }
        if (map['attachments'] == null) {
          map['attachments'] = <Map<String, dynamic>>[];
          changed = true;
        }

        if (changed) {
          await journalBox.put(key, map);
        }
      }
    }

    // 2. Backfill version, updatedAt, and linkedJournalIds on projects
    for (final key in projectsBox.keys) {
      final raw = projectsBox.get(key);
      if (raw is Map) {
        final map = Map<String, dynamic>.from(raw);
        bool changed = false;

        if (map['version'] == null) {
          map['version'] = 1;
          changed = true;
        }
        if (map['updatedAt'] == null) {
          map['updatedAt'] = DateTime.now().toIso8601String();
          changed = true;
        }
        if (map['linkedJournalIds'] == null) {
          final srcId = map['sourceJournalId'] as String?;
          map['linkedJournalIds'] = srcId != null ? [srcId] : <String>[];
          changed = true;
        }

        if (changed) {
          await projectsBox.put(key, map);
        }
      }
    }

    // 3. Backfill version and updatedAt on tasks
    for (final key in tasksBox.keys) {
      final raw = tasksBox.get(key);
      if (raw is Map) {
        final map = Map<String, dynamic>.from(raw);
        bool changed = false;

        if (map['version'] == null) {
          map['version'] = 1;
          changed = true;
        }
        if (map['updatedAt'] == null) {
          map['updatedAt'] = DateTime.now().toIso8601String();
          changed = true;
        }

        if (changed) {
          await tasksBox.put(key, map);
        }
      }
    }
  }
}
