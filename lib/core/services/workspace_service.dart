import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../config/firebase_runtime_config.dart';
import '../models/models.dart';

class PermissionDeniedException implements Exception {
  final String message;
  const PermissionDeniedException(this.message);
  @override
  String toString() => 'PermissionDeniedException: $message';
}

/// Manages authentication, personal vs shared workspaces, RBAC roles,
/// invitations, and collaboration activity history.
class WorkspaceService extends ChangeNotifier {
  static final WorkspaceService instance = WorkspaceService._internal();
  WorkspaceService._internal();

  WorkspaceService.scoped();

  static const _uuid = Uuid();

  User? _firebaseUser;
  String _currentUserId = 'local_owner';
  String _currentUserName = 'You';
  String _currentUserEmail = '';
  WorkspaceRole _currentRole = WorkspaceRole.owner;
  Workspace? _activeWorkspace;

  final List<Workspace> _workspaces = [];
  final List<WorkspaceInvitation> _invitations = [];
  final List<CollaborationActivity> _activities = [];

  User? get firebaseUser => _firebaseUser;
  bool get isAuthenticated => _firebaseUser != null;
  String get currentUserId => _currentUserId;
  String get currentUserName => _currentUserName;
  String get currentUserEmail => _currentUserEmail;
  WorkspaceRole get currentRole => _currentRole;
  Workspace? get activeWorkspace => _activeWorkspace;
  List<Workspace> get workspaces => List.unmodifiable(_workspaces);
  List<WorkspaceInvitation> get invitations => List.unmodifiable(_invitations);
  List<CollaborationActivity> get activities => List.unmodifiable(_activities);

  StreamSubscription<User?>? _authSub;

  void initialize() {
    if (_activeWorkspace == null) {
      final now = DateTime.now();
      _activeWorkspace = Workspace(
        id: 'personal_local',
        name: 'Personal Workspace',
        isPersonal: true,
        ownerId: _currentUserId,
        createdAt: now,
        updatedAt: now,
      );
      _workspaces.add(_activeWorkspace!);
    }

    if (FirebaseRuntimeConfig.isFirebaseReady) {
      _authSub ??= FirebaseAuth.instance.authStateChanges().listen((user) {
        _firebaseUser = user;
        if (user != null) {
          _currentUserId = user.uid;
          _currentUserName = user.displayName?.isNotEmpty == true
              ? user.displayName!
              : (user.email?.split('@').first ?? 'Member');
          _currentUserEmail = user.email ?? '';
        }
        notifyListeners();
      });
    }
  }

  Future<void> signInWithEmail({
    required String email,
    required String password,
  }) async {
    if (!FirebaseRuntimeConfig.isFirebaseReady) {
      throw StateError(
        FirebaseRuntimeConfig.initError ??
            'Firebase Authentication is not configured for this build.',
      );
    }
    final cred = await FirebaseAuth.instance.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    _firebaseUser = cred.user;
    if (_firebaseUser != null) {
      _currentUserId = _firebaseUser!.uid;
      _currentUserEmail = _firebaseUser!.email ?? email.trim();
      _currentUserName =
          _firebaseUser!.displayName ?? _currentUserEmail.split('@').first;
    }
    notifyListeners();
  }

  Future<void> registerWithEmail({
    required String name,
    required String email,
    required String password,
  }) async {
    if (!FirebaseRuntimeConfig.isFirebaseReady) {
      throw StateError(
        FirebaseRuntimeConfig.initError ??
            'Firebase Authentication is not configured for this build.',
      );
    }
    final cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    await cred.user?.updateDisplayName(name.trim());
    _firebaseUser = cred.user;
    _currentUserId = cred.user?.uid ?? _currentUserId;
    _currentUserName = name.trim();
    _currentUserEmail = email.trim();
    notifyListeners();
  }

  Future<void> signOut() async {
    if (FirebaseRuntimeConfig.isFirebaseReady) {
      await FirebaseAuth.instance.signOut();
    }
    _firebaseUser = null;
    _currentUserId = 'local_owner';
    notifyListeners();
  }

  void setLocalProfile({required String name, String email = ''}) {
    _currentUserName = name.trim().isEmpty ? 'You' : name.trim();
    _currentUserEmail = email.trim();
    notifyListeners();
  }

  void setActiveWorkspace(Workspace workspace, {WorkspaceRole? role}) {
    _activeWorkspace = workspace;
    if (role != null) {
      _currentRole = role;
    } else if (workspace.ownerId == _currentUserId) {
      _currentRole = WorkspaceRole.owner;
    }
    notifyListeners();
  }

  void setCurrentRoleForTesting(WorkspaceRole role) {
    _currentRole = role;
    notifyListeners();
  }

  void requireEditPermission() {
    if (!_currentRole.canEdit) {
      throw const PermissionDeniedException(
        'Viewers have read-only access and cannot modify workspace items.',
      );
    }
  }

  void requireInvitePermission() {
    if (!_currentRole.canInvite) {
      throw const PermissionDeniedException(
        'Only workspace Owners and Admins can invite members or manage roles.',
      );
    }
  }

  Future<Workspace> createSharedWorkspace(String name) async {
    if (!FirebaseRuntimeConfig.isFirebaseReady || !isAuthenticated) {
      throw StateError(
        'Sign in with a configured account to create a shared workspace.',
      );
    }
    final now = DateTime.now();
    final ws = Workspace(
      id: 'ws_${_uuid.v4()}',
      name: name.trim(),
      isPersonal: false,
      ownerId: _currentUserId,
      createdAt: now,
      updatedAt: now,
    );
    await FirebaseFirestore.instance.collection('workspaces').doc(ws.id).set({
      ...ws.toMap(),
      'memberRoles': {_currentUserId: WorkspaceRole.owner.toShortString()},
    });
    _workspaces.add(ws);
    _activeWorkspace = ws;
    _currentRole = WorkspaceRole.owner;

    recordActivity(
      action: 'created shared workspace "${ws.name}"',
      targetType: 'workspace',
      targetId: ws.id,
    );
    notifyListeners();
    return ws;
  }

  Future<WorkspaceInvitation> inviteMember({
    required String email,
    required WorkspaceRole role,
  }) async {
    requireInvitePermission();
    if (!FirebaseRuntimeConfig.isFirebaseReady || !isAuthenticated ||
        _activeWorkspace == null || _activeWorkspace!.isPersonal) {
      throw StateError('Sign in and select a shared workspace before inviting someone.');
    }
    final wsId = _activeWorkspace?.id ?? 'personal_local';
    final invite = WorkspaceInvitation(
      id: 'inv_${_uuid.v4()}',
      workspaceId: wsId,
      email: email.trim().toLowerCase(),
      role: role,
      invitedBy: _currentUserId,
      status: 'pending',
      createdAt: DateTime.now(),
    );
    await FirebaseFirestore.instance
          .collection('workspaces/$wsId/invitations')
          .doc(invite.id)
          .set(invite.toMap());
    _invitations.insert(0, invite);

    recordActivity(
      action: 'invited ${invite.email} as ${role.toShortString()}',
      targetType: 'invitation',
      targetId: invite.id,
    );
    notifyListeners();
    return invite;
  }

  void recordActivity({
    required String action,
    required String targetType,
    required String targetId,
  }) {
    final activity = CollaborationActivity(
      id: 'act_${_uuid.v4()}',
      workspaceId: _activeWorkspace?.id ?? 'personal_local',
      actorId: _currentUserId,
      actorName: _currentUserName,
      action: action,
      targetType: targetType,
      targetId: targetId,
      timestamp: DateTime.now(),
    );
    _activities.insert(0, activity);
    notifyListeners();
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }
}
