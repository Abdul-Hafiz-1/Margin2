import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../models/models.dart';
import '../../theme/colors.dart';
import '../repositories/analysis_repository.dart';
import '../repositories/blueprint_repository.dart';
import '../repositories/decision_repository.dart';
import '../repositories/journal_repository.dart';
import '../repositories/project_repository.dart';
import '../repositories/task_repository.dart';
import '../repositories/team_repository.dart';
import '../repositories/sync_queue_repository.dart';
import '../repositories/local/local_analysis_repository.dart';
import '../repositories/local/local_blueprint_repository.dart';
import '../repositories/local/local_decision_repository.dart';
import '../repositories/local/local_journal_repository.dart';
import '../repositories/local/local_project_repository.dart';
import '../repositories/local/local_task_repository.dart';
import '../repositories/local/local_team_repository.dart';
import '../repositories/local/local_sync_queue_repository.dart';
import 'storage_service.dart';
import 'sync_engine.dart';
import 'workspace_service.dart';

class StateService extends ChangeNotifier {
  static final StateService instance = StateService._internal();
  StateService._internal();

  /// Scoped constructor for isolated unit/integration tests.
  StateService.scoped();

  static const _uuid = Uuid();

  String userName = '';
  String userEmail = '';
  String workspaceName = 'Personal Workspace';

  List<JournalEntry> journalEntries = [];
  List<Project> projects = [];
  List<TaskItem> tasks = [];
  List<TeamMember> teamMembers = [];
  List<TeamMessage> teamMessages = [];
  List<NotificationItem> notifications = [];
  List<Decision> decisions = [];
  List<Blueprint> blueprints = [];

  String? currentFocusProjectId;
  bool isStorageInitialized = false;
  StorageSecurityException? storageSecurityError;

  JournalRepository? _journalRepo;
  ProjectRepository? _projectRepo;
  TaskRepository? _taskRepo;
  TeamRepository? _teamRepo;
  SyncQueueRepository? _syncQueueRepo;
  AnalysisRepository? _analysisRepo;
  BlueprintRepository? _blueprintRepo;
  DecisionRepository? _decisionRepo;
  SyncEngine? _syncEngine;

  JournalRepository get journalRepository =>
      _journalRepo ?? LocalJournalRepository();
  ProjectRepository get projectRepository =>
      _projectRepo ?? LocalProjectRepository();
  TaskRepository get taskRepository => _taskRepo ?? LocalTaskRepository();
  TeamRepository get teamRepository => _teamRepo ?? LocalTeamRepository();
  SyncQueueRepository get syncQueueRepository =>
      _syncQueueRepo ?? LocalSyncQueueRepository();
  AnalysisRepository get analysisRepository =>
      _analysisRepo ?? LocalAnalysisRepository();
  BlueprintRepository get blueprintRepository =>
      _blueprintRepo ?? LocalBlueprintRepository();
  DecisionRepository get decisionRepository =>
      _decisionRepo ?? LocalDecisionRepository();
  SyncEngine? get syncEngine => _syncEngine;

  /// Initializes encrypted storage and hydrates repositories from disk.
  /// Does NOT inject fake sample data in production; starts cleanly empty.
  Future<void> initialize({
    StorageService? storageService,
    JournalRepository? journalRepo,
    ProjectRepository? projectRepo,
    TaskRepository? taskRepo,
    TeamRepository? teamRepo,
    SyncQueueRepository? syncQueueRepo,
    AnalysisRepository? analysisRepo,
    BlueprintRepository? blueprintRepo,
    DecisionRepository? decisionRepo,
    RemoteSyncAdapter? remoteSyncAdapter,
  }) async {
    storageSecurityError = null;
    final storage = storageService ?? StorageService.instance;
    try {
      if (!storage.isInitialized) {
        await storage.initialize();
      }
    } on StorageSecurityException catch (e) {
      storageSecurityError = e;
      isStorageInitialized = false;
      notifyListeners();
      return;
    }

    _journalRepo = journalRepo ?? LocalJournalRepository(storage);
    _projectRepo = projectRepo ?? LocalProjectRepository(storage);
    _taskRepo = taskRepo ?? LocalTaskRepository(storage);
    _teamRepo = teamRepo ?? LocalTeamRepository(storage);
    _syncQueueRepo = syncQueueRepo ?? LocalSyncQueueRepository(storage);
    _analysisRepo = analysisRepo ?? LocalAnalysisRepository(storage);
    _blueprintRepo = blueprintRepo ?? LocalBlueprintRepository(storage);
    _decisionRepo = decisionRepo ?? LocalDecisionRepository(storage);

    _syncEngine = SyncEngine(
      syncQueueRepository: _syncQueueRepo!,
      remoteAdapter: remoteSyncAdapter ?? FirestoreRemoteSyncAdapter(),
      connectivityChecker: () async {
        try {
          final results = await Connectivity().checkConnectivity();
          return results.any((r) => r != ConnectivityResult.none);
        } catch (_) {
          return false;
        }
      },
    );

    projects = await _projectRepo!.getProjects(includeArchived: true);
    tasks = await _taskRepo!.getTasks();
    journalEntries = await _journalRepo!.getEntries();
    teamMembers = await _teamRepo!.getMembers();
    teamMessages = await _teamRepo!.getMessages();

    // Load decisions for all projects
    decisions = [];
    for (final p in projects) {
      final projDecisions = await _decisionRepo!.getDecisionsForProject(p.id);
      decisions.addAll(projDecisions);
    }

    if (projects.isNotEmpty) {
      currentFocusProjectId ??= projects.first.id;
    }

    await _syncEngine!.refreshPendingCount();
    isStorageInitialized = true;
    notifyListeners();
  }

  /// Explicit debug/preview helper — never called automatically in production.
  @visibleForTesting
  Future<void> seedDemoDataForPreview() async {
    if (projects.isNotEmpty || journalEntries.isNotEmpty) return;

    final demoProject = Project(
      id: 'proj_demo_1',
      name: 'MARGIN Preview',
      category: 'Product',
      description: 'Preview workspace project for development testing.',
      progress: 0.35,
      priority: TaskPriority.medium,
      nextMilestone: 'Capture first thought',
      colorValue: MarginColors.lavender.toARGB32(),
      iconName: 'sparkles',
    );
    await addProject(demoProject);
  }

  Project? get currentFocusProject {
    if (projects.isEmpty || currentFocusProjectId == null) return null;
    for (final p in projects) {
      if (p.id == currentFocusProjectId) return p;
    }
    return projects.first;
  }

  void setFocusProject(String projectId) {
    currentFocusProjectId = projectId;
    notifyListeners();
  }

  Future<void> addJournalEntry(JournalEntry entry) async {
    WorkspaceService.instance.requireEditPermission();
    if (_journalRepo != null) {
      await _journalRepo!.saveEntry(entry);
    }
    journalEntries.insert(0, entry);
    notifyListeners();
    await _enqueueSync(
      entityType: 'journal',
      entityId: entry.id,
      action: 'create',
      payload: entry.toMap(),
      version: entry.version,
      updatedAt: entry.updatedAt,
    );
  }

  Future<void> updateJournalEntry(JournalEntry entry) async {
    WorkspaceService.instance.requireEditPermission();
    final updated = entry.copyWith(
      version: entry.version + 1,
      updatedAt: DateTime.now(),
    );
    if (_journalRepo != null) {
      await _journalRepo!.saveEntry(updated);
    }
    final index = journalEntries.indexWhere((e) => e.id == updated.id);
    if (index != -1) {
      journalEntries[index] = updated;
    } else {
      journalEntries.insert(0, updated);
    }
    notifyListeners();

    await _enqueueSync(
      entityType: 'journal',
      entityId: updated.id,
      action: 'update',
      payload: updated.toMap(),
      version: updated.version,
      updatedAt: updated.updatedAt,
    );
  }

  Future<void> deleteJournalEntry(String id) async {
    WorkspaceService.instance.requireEditPermission();
    if (_journalRepo != null) {
      await _journalRepo!.deleteEntry(id);
    }
    journalEntries.removeWhere((e) => e.id == id);
    notifyListeners();
    await _enqueueSync(
      entityType: 'journal',
      entityId: id,
      action: 'delete',
      payload: {'id': id},
      version: 1,
      updatedAt: DateTime.now(),
    );
  }

  Future<void> toggleTaskCompletion(String taskId) async {
    WorkspaceService.instance.requireEditPermission();
    final taskIndex = tasks.indexWhere((t) => t.id == taskId);
    if (taskIndex != -1) {
      final updated = tasks[taskIndex].copyWith(
        isCompleted: !tasks[taskIndex].isCompleted,
        version: tasks[taskIndex].version + 1,
        updatedAt: DateTime.now(),
      );
      tasks[taskIndex] = updated;
      notifyListeners();

      if (_taskRepo != null) {
        await _taskRepo!.saveTask(updated);
      }
      await _enqueueSync(
        entityType: 'task',
        entityId: taskId,
        action: 'update',
        payload: updated.toMap(),
        version: updated.version,
        updatedAt: updated.updatedAt,
      );
    }
  }

  Future<void> addTask(TaskItem task) async {
    WorkspaceService.instance.requireEditPermission();
    tasks.insert(0, task);
    notifyListeners();

    if (_taskRepo != null) {
      await _taskRepo!.saveTask(task);
    }
    await _enqueueSync(
      entityType: 'task',
      entityId: task.id,
      action: 'create',
      payload: task.toMap(),
      version: task.version,
      updatedAt: task.updatedAt,
    );
  }

  Future<void> addProject(Project project) async {
    WorkspaceService.instance.requireEditPermission();
    projects.add(project);
    currentFocusProjectId ??= project.id;
    notifyListeners();

    if (_projectRepo != null) {
      await _projectRepo!.saveProject(project);
    }
    await _enqueueSync(
      entityType: 'project',
      entityId: project.id,
      action: 'create',
      payload: project.toMap(),
      version: project.version,
      updatedAt: project.updatedAt,
    );
  }

  Future<void> updateProject(Project project) async {
    WorkspaceService.instance.requireEditPermission();
    final updated = project.copyWith(
      version: project.version + 1,
      updatedAt: DateTime.now(),
    );
    final idx = projects.indexWhere((p) => p.id == updated.id);
    if (idx != -1) {
      projects[idx] = updated;
    } else {
      projects.add(updated);
    }
    notifyListeners();

    if (_projectRepo != null) {
      await _projectRepo!.saveProject(updated);
    }
    await _enqueueSync(
      entityType: 'project',
      entityId: updated.id,
      action: 'update',
      payload: updated.toMap(),
      version: updated.version,
      updatedAt: updated.updatedAt,
    );
  }

  Future<void> addDecision(Decision decision) async {
    WorkspaceService.instance.requireEditPermission();
    decisions.insert(0, decision);
    notifyListeners();

    if (_decisionRepo != null) {
      await _decisionRepo!.saveDecision(decision);
    }
    await _enqueueSync(
      entityType: 'decision',
      entityId: decision.id,
      action: 'create',
      payload: decision.toMap(),
      version: decision.version,
      updatedAt: decision.createdAt,
    );
  }

  /// Atomically persists user-approved proposals from an [AnalysisResult]
  /// into Projects, Tasks, and Decisions, retaining bidirectional links
  /// between the originating JournalEntry and created entities.
  Future<Project> approveAnalysisProposals({
    required JournalEntry entry,
    required AnalysisResult analysis,
    required String projectName,
    required String projectCategory,
    required String projectDescription,
    required TaskPriority priority,
    required List<AnalysisProposal> selectedTasks,
    required List<String> approvedDecisions,
    Project? existingProject,
  }) async {
    final project = await applyAnalysisSelection(
      entry: entry,
      analysis: analysis,
      projectName: projectName,
      projectCategory: projectCategory,
      projectDescription: projectDescription,
      priority: priority,
      selectedTasks: selectedTasks,
      approvedDecisions: approvedDecisions,
      existingProject: existingProject,
    );
    return project!;
  }

  /// Applies exactly what the person selected in a review.
  ///
  /// Every part is optional: they can save the insight alone, create tasks
  /// without a project, or create a project. No due date is invented, and
  /// nothing is written unless the caller has edit permission.
  Future<Project?> applyAnalysisSelection({
    required JournalEntry entry,
    required AnalysisResult analysis,
    String? projectName,
    String projectCategory = 'General',
    String projectDescription = '',
    TaskPriority priority = TaskPriority.medium,
    List<AnalysisProposal> selectedTasks = const [],
    List<String> approvedDecisions = const [],
    Project? existingProject,
    String? workspaceId,
  }) async {
    WorkspaceService.instance.requireEditPermission();
    final now = DateTime.now();
    final targetWorkspaceId =
        workspaceId ?? WorkspaceService.instance.activeWorkspace?.id;

    Project? targetProject = existingProject;
    final wantsProject =
        projectName != null && projectName.trim().isNotEmpty;

    if (wantsProject) {
      if (targetProject != null) {
        final linkedIds = List<String>.from(targetProject.linkedJournalIds);
        if (!linkedIds.contains(entry.id)) linkedIds.add(entry.id);
        final updatedDecisions = List<String>.from(targetProject.decisions)
          ..addAll(
            approvedDecisions.where((d) => !targetProject!.decisions.contains(d)),
          );
        targetProject = targetProject.copyWith(
          linkedJournalIds: linkedIds,
          decisions: updatedDecisions,
          sourceAnalysisId: targetProject.sourceAnalysisId ?? analysis.id,
          version: targetProject.version + 1,
          updatedAt: now,
        );
        await updateProject(targetProject);
      } else {
        targetProject = Project(
          id: 'proj_${_uuid.v4()}',
          name: projectName.trim(),
          category: projectCategory,
          description: projectDescription,
          progress: 0.0,
          priority: priority,
          nextMilestone: analysis.milestones.isNotEmpty
              ? analysis.milestones.first
              : '',
          dueDate: null,
          colorValue: MarginColors.lavender.toARGB32(),
          iconName: 'sparkles',
          decisions: approvedDecisions,
          sourceJournalId: entry.id,
          sourceAnalysisId: analysis.id,
          linkedJournalIds: [entry.id],
          ownerId: WorkspaceService.instance.currentUserId,
          workspaceId: targetWorkspaceId,
        );
        await addProject(targetProject);
      }
    }

    // Create ONLY the tasks the person kept selected. A due date exists only
    // when the proposal actually carried one.
    for (final proposal in selectedTasks) {
      if (!proposal.isSelected) continue;
      final task = TaskItem(
        id: 'task_${_uuid.v4()}',
        title: proposal.title,
        description: proposal.description.isNotEmpty ? proposal.description : null,
        priority: proposal.priority,
        dueDate: proposal.dueDate,
        projectId: targetProject?.id,
        projectName: targetProject?.name,
        sourceJournalId: entry.id,
        sourceAnalysisId: analysis.id,
        workspaceId: targetWorkspaceId,
      );
      await addTask(task);
    }

    for (final title in approvedDecisions) {
      await addDecision(
        Decision(
          id: 'dec_${_uuid.v4()}',
          projectId: targetProject?.id ?? '',
          sourceJournalId: entry.id,
          sourceAnalysisId: analysis.id,
          title: title,
          createdAt: now,
          authorId: WorkspaceService.instance.currentUserId,
        ),
      );
    }

    final approvedAnalysis = analysis.copyWith(
      metadata: analysis.metadata.copyWith(status: AnalysisStatus.approved),
    );
    if (_analysisRepo != null) {
      await _analysisRepo!.saveAnalysis(approvedAnalysis);
    }

    final linkedProjIds = List<String>.from(entry.linkedProjectIds);
    if (targetProject != null && !linkedProjIds.contains(targetProject.id)) {
      linkedProjIds.add(targetProject.id);
    }
    final revisions = List<String>.from(entry.analysisRevisions);
    if (!revisions.contains(analysis.id)) {
      revisions.add(analysis.id);
    }
    final updatedEntry = entry.copyWith(
      linkedProjectId: targetProject?.id ?? entry.linkedProjectId,
      linkedProjectName: targetProject?.name ?? entry.linkedProjectName,
      linkedProjectIds: linkedProjIds,
      latestAnalysisId: analysis.id,
      analysisRevisions: revisions,
      isAnalyzed: true,
      insight: approvedAnalysis.toAIInsight(),
    );
    await updateJournalEntry(updatedEntry);

    WorkspaceService.instance.recordActivity(
      action: targetProject != null
          ? 'approved analysis into project "${targetProject.name}"'
          : 'saved a reviewed insight',
      targetType: targetProject != null ? 'project' : 'journal',
      targetId: targetProject?.id ?? entry.id,
    );

    notifyListeners();
    return targetProject;
  }

  Future<void> updateTask(TaskItem task) async {
    WorkspaceService.instance.requireEditPermission();
    final updated = task.copyWith(
      version: task.version + 1,
      updatedAt: DateTime.now(),
    );
    final index = tasks.indexWhere((t) => t.id == updated.id);
    if (index == -1) return;
    tasks[index] = updated;
    notifyListeners();

    if (_taskRepo != null) {
      await _taskRepo!.saveTask(updated);
    }
    await _enqueueSync(
      entityType: 'task',
      entityId: updated.id,
      action: 'update',
      payload: updated.toMap(),
      version: updated.version,
      updatedAt: updated.updatedAt,
    );
  }

  Future<void> deleteTask(String taskId) async {
    WorkspaceService.instance.requireEditPermission();
    final removed = tasks.where((t) => t.id == taskId).firstOrNull;
    if (removed == null) return;
    tasks.removeWhere((t) => t.id == taskId);
    notifyListeners();

    await _enqueueSync(
      entityType: 'task',
      entityId: taskId,
      action: 'delete',
      payload: {'id': taskId},
      version: removed.version,
      updatedAt: DateTime.now(),
    );
  }

  /// Persists an immutable Blueprint revision and applies ONLY approved sections
  /// to the linked Project, Tasks, and Decisions.
  Future<Blueprint> approveBlueprintRevision({
    required Blueprint draftBlueprint,
    required JournalEntry entry,
    Project? linkedProject,
  }) async {
    WorkspaceService.instance.requireEditPermission();
    final now = DateTime.now();

    final existingRevisions = linkedProject != null
        ? await blueprintRepository.getRevisionsForProject(linkedProject.id)
        : await blueprintRepository.getRevisionsForJournal(entry.id);
    final nextVersion = existingRevisions.isEmpty
        ? 1
        : existingRevisions.first.version + 1;

    final savedBlueprint = draftBlueprint.copyWith(
      id: 'bp_${_uuid.v4()}',
      projectId: linkedProject?.id ?? draftBlueprint.projectId,
      version: nextVersion,
      updatedAt: now,
      isFullApproved:
          draftBlueprint.approvedSections.values.every((approved) => approved),
    );

    if (_blueprintRepo != null) {
      await _blueprintRepo!.saveBlueprint(savedBlueprint);
    }
    blueprints.insert(0, savedBlueprint);

    await _enqueueSync(
      entityType: 'blueprint',
      entityId: savedBlueprint.id,
      action: 'create',
      payload: savedBlueprint.toMap(),
      version: savedBlueprint.version,
      updatedAt: savedBlueprint.updatedAt,
    );

    // Apply ONLY approved sections to linked project
    Project? targetProject = linkedProject;
    if (targetProject == null && entry.linkedProjectId != null) {
      targetProject = projects
          .where((p) => p.id == entry.linkedProjectId)
          .firstOrNull;
    }

    if (targetProject != null) {
      final approved = savedBlueprint.approvedSections;
      var updatedProject = targetProject.copyWith(
        latestBlueprintId: savedBlueprint.id,
      );

      if (approved['objective'] == true &&
          savedBlueprint.objective.trim().isNotEmpty) {
        updatedProject =
            updatedProject.copyWith(description: savedBlueprint.objective.trim());
      }
      if (approved['milestones'] == true &&
          savedBlueprint.milestones.isNotEmpty) {
        updatedProject = updatedProject.copyWith(
          nextMilestone: savedBlueprint.milestones.first,
        );
      }
      if (approved['decisions'] == true &&
          savedBlueprint.decisions.isNotEmpty) {
        final mergedDecisions = List<String>.from(updatedProject.decisions);
        for (final d in savedBlueprint.decisions) {
          if (!mergedDecisions.contains(d)) {
            mergedDecisions.add(d);
            await addDecision(
              Decision(
                id: 'dec_${_uuid.v4()}',
                projectId: updatedProject.id,
                sourceJournalId: entry.id,
                sourceAnalysisId: savedBlueprint.sourceAnalysisId,
                title: d,
                createdAt: now,
                authorId: WorkspaceService.instance.currentUserId,
              ),
            );
          }
        }
        updatedProject = updatedProject.copyWith(decisions: mergedDecisions);
      }

      if (approved['tasks'] == true) {
        for (final t in savedBlueprint.proposedTasks) {
          if (!t.isSelected) continue;
          await addTask(
            TaskItem(
              id: 'task_${_uuid.v4()}',
              title: t.title,
              description: t.description.isNotEmpty ? t.description : null,
              priority: t.priority,
              projectId: updatedProject.id,
              projectName: updatedProject.name,
              sourceJournalId: entry.id,
              sourceAnalysisId: savedBlueprint.sourceAnalysisId,
              workspaceId: WorkspaceService.instance.activeWorkspace?.id,
            ),
          );
        }
      }

      await updateProject(updatedProject);
    }

    WorkspaceService.instance.recordActivity(
      action: 'saved Blueprint v${savedBlueprint.version}',
      targetType: 'blueprint',
      targetId: savedBlueprint.id,
    );

    notifyListeners();
    return savedBlueprint;
  }

  Future<void> addTeamMessage(TeamMessage message) async {
    WorkspaceService.instance.requireEditPermission();
    teamMessages.add(message);
    notifyListeners();

    if (_teamRepo != null) {
      await _teamRepo!.sendMessage(message);
    }
    await _enqueueSync(
      entityType: 'message',
      entityId: message.id,
      action: 'create',
      payload: message.toMap(),
      version: 1,
      updatedAt: message.timestamp,
    );
  }

  void markNotificationAsRead(String id) {
    final idx = notifications.indexWhere((n) => n.id == id);
    if (idx != -1) {
      notifications[idx].isRead = true;
      notifyListeners();
    }
  }

  Future<void> _enqueueSync({
    required String entityType,
    required String entityId,
    required String action,
    required Map<String, dynamic> payload,
    required int version,
    required DateTime updatedAt,
  }) async {
    if (_syncQueueRepo == null) return;
    await _syncQueueRepo!.enqueueOperation(
      SyncOperation(
        id: 'sync_${_uuid.v4()}',
        entityType: entityType,
        entityId: entityId,
        action: action,
        payload: payload,
        entityVersion: version,
        entityUpdatedAt: updatedAt,
        timestamp: DateTime.now(),
      ),
    );
    await _syncEngine?.refreshPendingCount();
  }
}
