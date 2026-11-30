import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'storage_migration.dart';

/// Thrown when secure key access or encrypted database initialization fails.
/// MARGIN never silently downgrades to unencrypted storage.
class StorageSecurityException implements Exception {
  final String message;
  final Object? cause;
  final bool isKeyUnavailable;

  const StorageSecurityException(
    this.message, {
    this.cause,
    this.isKeyUnavailable = false,
  });

  @override
  String toString() => 'StorageSecurityException: $message';
}

/// Abstraction over platform secure key storage so production uses
/// FlutterSecureStorage and tests can inject deterministic or failing stores.
abstract class SecureKeyStore {
  Future<String?> readKey(String keyName);
  Future<void> writeKey(String keyName, String base64Value);
  Future<void> deleteKey(String keyName);
}

class PlatformSecureKeyStore implements SecureKeyStore {
  final FlutterSecureStorage _storage;

  const PlatformSecureKeyStore([
    this._storage = const FlutterSecureStorage(),
  ]);

  @override
  Future<String?> readKey(String keyName) => _storage.read(key: keyName);

  @override
  Future<void> writeKey(String keyName, String base64Value) =>
      _storage.write(key: keyName, value: base64Value);

  @override
  Future<void> deleteKey(String keyName) => _storage.delete(key: keyName);
}

class StorageService {
  static final StorageService instance = StorageService._internal();
  StorageService._internal();

  /// Dedicated instance constructor for isolated tests or scoped DI.
  StorageService.scoped();

  static const String _encryptionKeyName = 'margin_hive_encryption_key_v1';

  // Box names
  static const String journalBoxName = 'margin_journal_entries';
  static const String projectsBoxName = 'margin_projects';
  static const String tasksBoxName = 'margin_tasks';
  static const String teamMembersBoxName = 'margin_team_members';
  static const String teamMessagesBoxName = 'margin_team_messages';
  static const String syncQueueBoxName = 'margin_sync_queue';
  static const String settingsBoxName = 'margin_settings';
  static const String analysesBoxName = 'margin_analyses';
  static const String blueprintsBoxName = 'margin_blueprints';
  static const String decisionsBoxName = 'margin_decisions';
  static const String workspacesBoxName = 'margin_workspaces';
  static const String invitationsBoxName = 'margin_invitations';
  static const String activitiesBoxName = 'margin_activities';

  bool _initialized = false;
  bool get isInitialized => _initialized;

  String? _lastSecurityError;
  String? get lastSecurityError => _lastSecurityError;

  int _schemaVersion = StorageMigration.currentSchemaVersion;
  int get schemaVersion => _schemaVersion;

  late Box _journalBox;
  late Box _projectsBox;
  late Box _tasksBox;
  late Box _teamMembersBox;
  late Box _teamMessagesBox;
  late Box _syncQueueBox;
  late Box _settingsBox;
  late Box _analysesBox;
  late Box _blueprintsBox;
  late Box _decisionsBox;
  late Box _workspacesBox;
  late Box _invitationsBox;
  late Box _activitiesBox;

  Box get journalBox => _journalBox;
  Box get projectsBox => _projectsBox;
  Box get tasksBox => _tasksBox;
  Box get teamMembersBox => _teamMembersBox;
  Box get teamMessagesBox => _teamMessagesBox;
  Box get syncQueueBox => _syncQueueBox;
  Box get settingsBox => _settingsBox;
  Box get analysesBox => _analysesBox;
  Box get blueprintsBox => _blueprintsBox;
  Box get decisionsBox => _decisionsBox;
  Box get workspacesBox => _workspacesBox;
  Box get invitationsBox => _invitationsBox;
  Box get activitiesBox => _activitiesBox;

  /// Initializes Hive, obtains or generates a 256-bit AES encryption key
  /// strictly from secure storage, opens encrypted boxes, and runs migrations.
  ///
  /// Throws [StorageSecurityException] if secure storage or encrypted box
  /// opening fails. Never falls back to unencrypted boxes or hardcoded keys.
  Future<void> initialize({
    bool inMemory = false,
    Uint8List? overrideKey,
    SecureKeyStore? keyStore,
  }) async {
    if (_initialized) return;
    _lastSecurityError = null;

    try {
      if (!inMemory) {
        await Hive.initFlutter();
      }

      final Uint8List encryptionKey;
      if (overrideKey != null) {
        if (overrideKey.length != 32) {
          throw const StorageSecurityException(
            'Encryption key must be exactly 32 bytes (256-bit AES).',
            isKeyUnavailable: true,
          );
        }
        encryptionKey = overrideKey;
      } else {
        encryptionKey = await _getOrCreateEncryptionKey(
          keyStore ?? const PlatformSecureKeyStore(),
        );
      }

      final cipher = HiveAesCipher(encryptionKey);

      _journalBox = await _openEncryptedBox(journalBoxName, cipher);
      _projectsBox = await _openEncryptedBox(projectsBoxName, cipher);
      _tasksBox = await _openEncryptedBox(tasksBoxName, cipher);
      _teamMembersBox = await _openEncryptedBox(teamMembersBoxName, cipher);
      _teamMessagesBox = await _openEncryptedBox(teamMessagesBoxName, cipher);
      _syncQueueBox = await _openEncryptedBox(syncQueueBoxName, cipher);
      _settingsBox = await _openEncryptedBox(settingsBoxName, cipher);
      _analysesBox = await _openEncryptedBox(analysesBoxName, cipher);
      _blueprintsBox = await _openEncryptedBox(blueprintsBoxName, cipher);
      _decisionsBox = await _openEncryptedBox(decisionsBoxName, cipher);
      _workspacesBox = await _openEncryptedBox(workspacesBoxName, cipher);
      _invitationsBox = await _openEncryptedBox(invitationsBoxName, cipher);
      _activitiesBox = await _openEncryptedBox(activitiesBoxName, cipher);

      _schemaVersion = await StorageMigration.migrateIfNeeded(
        settingsBox: _settingsBox,
        journalBox: _journalBox,
        projectsBox: _projectsBox,
        tasksBox: _tasksBox,
      );

      _initialized = true;
    } on StorageSecurityException catch (e) {
      _lastSecurityError = e.message;
      rethrow;
    } catch (e) {
      final err = StorageSecurityException(
        'Encrypted local storage failed to initialize: $e',
        cause: e,
      );
      _lastSecurityError = err.message;
      throw err;
    }
  }

  Future<Box> _openEncryptedBox(String name, HiveAesCipher cipher) async {
    if (Hive.isBoxOpen(name)) {
      return Hive.box(name);
    }
    try {
      return await Hive.openBox(
        name,
        encryptionCipher: cipher,
      );
    } catch (e) {
      throw StorageSecurityException(
        'Unable to decrypt or open local box "$name". Data will not be exposed unencrypted.',
        cause: e,
      );
    }
  }

  Future<Uint8List> _getOrCreateEncryptionKey(SecureKeyStore keyStore) async {
    try {
      final existingKeyBase64 = await keyStore.readKey(_encryptionKeyName);
      if (existingKeyBase64 != null && existingKeyBase64.isNotEmpty) {
        final decoded = base64Decode(existingKeyBase64);
        if (decoded.length == 32) {
          return Uint8List.fromList(decoded);
        }
        throw const StorageSecurityException(
          'Stored encryption key is corrupted (invalid length).',
          isKeyUnavailable: true,
        );
      }

      // Generate a new 32-byte (256-bit) cryptographically strong key
      final newKey = Hive.generateSecureKey();
      await keyStore.writeKey(_encryptionKeyName, base64Encode(newKey));
      return Uint8List.fromList(newKey);
    } on StorageSecurityException {
      rethrow;
    } catch (e) {
      throw StorageSecurityException(
        'Platform secure storage is unavailable. Cannot unlock encrypted workspace.',
        cause: e,
        isKeyUnavailable: true,
      );
    }
  }

  Future<void> clearAll() async {
    if (!_initialized) return;
    await _journalBox.clear();
    await _projectsBox.clear();
    await _tasksBox.clear();
    await _teamMembersBox.clear();
    await _teamMessagesBox.clear();
    await _syncQueueBox.clear();
    await _settingsBox.clear();
    await _analysesBox.clear();
    await _blueprintsBox.clear();
    await _decisionsBox.clear();
    await _workspacesBox.clear();
    await _invitationsBox.clear();
    await _activitiesBox.clear();
  }

  Future<void> close() async {
    if (!_initialized) return;
    await _journalBox.close();
    await _projectsBox.close();
    await _tasksBox.close();
    await _teamMembersBox.close();
    await _teamMessagesBox.close();
    await _syncQueueBox.close();
    await _settingsBox.close();
    await _analysesBox.close();
    await _blueprintsBox.close();
    await _decisionsBox.close();
    await _workspacesBox.close();
    await _invitationsBox.close();
    await _activitiesBox.close();
    _initialized = false;
  }
}
