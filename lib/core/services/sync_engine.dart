import 'dart:async';
import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../config/firebase_runtime_config.dart';
import '../models/models.dart';
import '../repositories/sync_queue_repository.dart';

enum SyncState { idle, syncing, offline, unauthenticated, unconfigured, error }

enum RemoteWriteOutcome { applied, idempotentDuplicate, conflictRemoteNewer }

class RemoteWriteResult {
  final RemoteWriteOutcome outcome;
  final Map<String, dynamic>? remoteSnapshot;
  const RemoteWriteResult(this.outcome, {this.remoteSnapshot});
}

abstract class RemoteSyncAdapter {
  Future<bool> isAuthenticated();
  Future<RemoteWriteResult> pushOperation(SyncOperation operation);
}

class FirestoreRemoteSyncAdapter implements RemoteSyncAdapter {
  @override
  Future<bool> isAuthenticated() async {
    if (!FirebaseRuntimeConfig.isFirebaseReady) return false;
    return FirebaseAuth.instance.currentUser != null;
  }

  @override
  Future<RemoteWriteResult> pushOperation(SyncOperation operation) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw StateError('User is not authenticated.');
    }

    final firestore = FirebaseFirestore.instance;
    final workspaceId = operation.payload['workspaceId'] as String?;
    if (workspaceId == null ||
        workspaceId.isEmpty ||
        workspaceId == 'personal_local') {
      throw StateError(
        'This item has no verified cloud workspace. It remains on this device.',
      );
    }
    final collectionPath = 'workspaces/$workspaceId/${operation.entityType}s';
    final docRef = firestore.collection(collectionPath).doc(operation.entityId);
    final idempotencyRef = firestore
        .collection('workspaces/$workspaceId/sync_receipts')
        .doc(operation.idempotencyKey);

    return firestore.runTransaction((tx) async {
      // 1. Idempotency check
      final receiptSnap = await tx.get(idempotencyRef);
      if (receiptSnap.exists) {
        return const RemoteWriteResult(RemoteWriteOutcome.idempotentDuplicate);
      }

      // 2. Conflict check (never silently overwrite newer user data)
      final existingSnap = await tx.get(docRef);
      if (existingSnap.exists) {
        final data = existingSnap.data() ?? {};
        final remoteVersion = (data['version'] as num?)?.toInt() ?? 0;
        final remoteUpdatedStr = data['updatedAt'] as String?;
        final remoteUpdatedAt = remoteUpdatedStr != null
            ? DateTime.tryParse(remoteUpdatedStr)
            : null;

        final remoteIsNewerVersion = remoteVersion > operation.entityVersion;
        final remoteIsNewerTime =
            remoteUpdatedAt != null &&
            remoteUpdatedAt.isAfter(operation.entityUpdatedAt) &&
            remoteVersion >= operation.entityVersion;

        if (remoteIsNewerVersion || remoteIsNewerTime) {
          return RemoteWriteResult(
            RemoteWriteOutcome.conflictRemoteNewer,
            remoteSnapshot: data,
          );
        }
      }

      if (operation.action == 'delete') {
        tx.delete(docRef);
      } else {
        tx.set(docRef, {
          ...operation.payload,
          'updatedBy': user.uid,
          'syncedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }

      tx.set(idempotencyRef, {
        'idempotencyKey': operation.idempotencyKey,
        'entityId': operation.entityId,
        'entityType': operation.entityType,
        'processedAt': FieldValue.serverTimestamp(),
      });

      return const RemoteWriteResult(RemoteWriteOutcome.applied);
    });
  }
}

class SyncEngine extends ChangeNotifier {
  final SyncQueueRepository syncQueueRepository;
  final RemoteSyncAdapter remoteAdapter;
  final Future<bool> Function() connectivityChecker;
  final Future<void> Function(
    String entityType,
    Map<String, dynamic> remoteData,
  )?
  onRemoteConflictDetected;

  SyncState _state = SyncState.idle;
  DateTime? _lastSyncedAt;
  String? _lastError;
  int _pendingCount = 0;
  int _conflictCount = 0;
  bool _isRunning = false;

  SyncEngine({
    required this.syncQueueRepository,
    required this.remoteAdapter,
    required this.connectivityChecker,
    this.onRemoteConflictDetected,
  });

  SyncState get state => _state;
  DateTime? get lastSyncedAt => _lastSyncedAt;
  String? get lastError => _lastError;
  int get pendingCount => _pendingCount;
  int get conflictCount => _conflictCount;

  static const int maxRetries = 5;

  Future<void> refreshPendingCount() async {
    _pendingCount = await syncQueueRepository.getPendingCount();
    final unresolved = await syncQueueRepository.getUnresolvedOperations();
    _conflictCount = unresolved.where((op) => op.status == 'conflict').length;
    if (unresolved.isNotEmpty && !_isRunning) {
      _state = SyncState.error;
      _lastError =
          'Some changes need attention and remain stored on this device.';
    }
    notifyListeners();
  }

  /// Processes pending operations in FIFO order with exponential backoff,
  /// idempotency keys, and conflict protection.
  Future<void> processQueue({DateTime? nowOverride}) async {
    if (_isRunning) return;
    _isRunning = true;
    final now = nowOverride ?? DateTime.now();

    try {
      await refreshPendingCount();
      if (_pendingCount == 0) {
        final unresolved = await syncQueueRepository.getUnresolvedOperations();
        _state = unresolved.isEmpty ? SyncState.idle : SyncState.error;
        if (unresolved.isNotEmpty) {
          _lastError =
              'Some changes need attention and remain stored on this device.';
        }
        notifyListeners();
        return;
      }

      if (!await connectivityChecker()) {
        _state = SyncState.offline;
        notifyListeners();
        return;
      }

      if (!await remoteAdapter.isAuthenticated()) {
        _state = FirebaseRuntimeConfig.isFirebaseReady
            ? SyncState.unauthenticated
            : SyncState.unconfigured;
        notifyListeners();
        return;
      }

      _state = SyncState.syncing;
      _lastError = null;
      notifyListeners();

      final pendingOps = await syncQueueRepository.getPendingOperations();
      for (final op in pendingOps) {
        if (op.nextRetryAt != null && op.nextRetryAt!.isAfter(now)) {
          continue;
        }

        try {
          final outcome = await remoteAdapter.pushOperation(op);
          if (outcome.outcome == RemoteWriteOutcome.conflictRemoteNewer) {
            _conflictCount++;
            // Keep the user's local mutation for explicit conflict resolution.
            // A newer remote record is not an acknowledgement of this write.
            op.status = 'conflict';
            op.lastError = 'A newer version exists in the workspace. Your local change was retained.';
            await syncQueueRepository.enqueueOperation(op);
            _lastError = op.lastError;
            _state = SyncState.error;
            if (outcome.remoteSnapshot != null &&
                onRemoteConflictDetected != null) {
              await onRemoteConflictDetected!(
                op.entityType,
                outcome.remoteSnapshot!,
              );
            }
            continue;
          }
          await syncQueueRepository.markCompleted(op.id);
        } catch (e) {
          op.retryCount += 1;
          op.lastError = e.toString();
          if (op.retryCount >= maxRetries) {
            op.status = 'failed';
          } else {
            final delaySeconds = math.pow(2, op.retryCount).toInt() * 5;
            op.nextRetryAt = now.add(Duration(seconds: delaySeconds));
          }
          await syncQueueRepository.enqueueOperation(op);
          _lastError = e.toString();
          _state = SyncState.error;
        }
      }

      _pendingCount = await syncQueueRepository.getPendingCount();
      final unresolved = await syncQueueRepository.getUnresolvedOperations();
      _conflictCount = unresolved.where((op) => op.status == 'conflict').length;
      if (unresolved.isNotEmpty) {
        _state = SyncState.error;
        _lastError ??=
            'Some changes need attention and remain stored on this device.';
      }
      if (_state != SyncState.error) {
        _lastSyncedAt = now;
        _state = SyncState.idle;
      }
      notifyListeners();
    } finally {
      _isRunning = false;
    }
  }
}
