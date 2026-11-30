import 'dart:convert';

enum TaskPriority { low, medium, high }

extension TaskPriorityExtension on TaskPriority {
  String toShortString() => toString().split('.').last;

  static TaskPriority fromString(String? value) {
    switch (value?.toLowerCase()) {
      case 'high':
        return TaskPriority.high;
      case 'medium':
        return TaskPriority.medium;
      case 'low':
      default:
        return TaskPriority.low;
    }
  }
}

enum ExecutionSource { local, cloud }

enum AnalysisStatus {
  queuedOffline,
  waitingForConsent,
  analyzingLocally,
  analyzingInCloud,
  streaming,
  validationFailure,
  providerFailure,
  retryAvailable,
  completedReviewNeeded,
  approved,
}

enum ProposalType { project, task, milestone, decision }

enum AttachmentUploadStatus { pending, uploaded, failed }

enum WorkspaceRole { owner, admin, member, viewer }

extension WorkspaceRolePermissions on WorkspaceRole {
  String toShortString() => toString().split('.').last;

  static WorkspaceRole fromString(String? value) {
    switch (value?.toLowerCase()) {
      case 'owner':
        return WorkspaceRole.owner;
      case 'admin':
        return WorkspaceRole.admin;
      case 'viewer':
        return WorkspaceRole.viewer;
      case 'member':
      default:
        return WorkspaceRole.member;
    }
  }

  bool get canEdit =>
      this == WorkspaceRole.owner ||
      this == WorkspaceRole.admin ||
      this == WorkspaceRole.member;

  bool get canInvite =>
      this == WorkspaceRole.owner || this == WorkspaceRole.admin;

  bool get canManageRoles =>
      this == WorkspaceRole.owner || this == WorkspaceRole.admin;

  bool get canDelete =>
      this == WorkspaceRole.owner || this == WorkspaceRole.admin;

  bool get canApproveBlueprints =>
      this == WorkspaceRole.owner ||
      this == WorkspaceRole.admin ||
      this == WorkspaceRole.member;
}

class ActionPlanItem {
  final String id;
  String title;
  bool isSelected;

  ActionPlanItem({
    required this.id,
    required this.title,
    this.isSelected = true,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'isSelected': isSelected,
    };
  }

  factory ActionPlanItem.fromMap(Map<String, dynamic> map) {
    return ActionPlanItem(
      id: map['id'] as String? ?? '',
      title: map['title'] as String? ?? '',
      isSelected: map['isSelected'] as bool? ?? true,
    );
  }

  String toJson() => jsonEncode(toMap());
  factory ActionPlanItem.fromJson(String source) =>
      ActionPlanItem.fromMap(jsonDecode(source) as Map<String, dynamic>);

  ActionPlanItem copyWith({
    String? id,
    String? title,
    bool? isSelected,
  }) {
    return ActionPlanItem(
      id: id ?? this.id,
      title: title ?? this.title,
      isSelected: isSelected ?? this.isSelected,
    );
  }
}

class AIInsight {
  final String detectedTitle;
  final String ideaDescription;
  final String category;
  final String priority;
  final String timeline;
  final List<String> keyPoints;
  final List<ActionPlanItem> actionPlan;
  final bool isCloudAnalyzed;

  AIInsight({
    required this.detectedTitle,
    required this.ideaDescription,
    required this.category,
    required this.priority,
    required this.timeline,
    required this.keyPoints,
    required this.actionPlan,
    this.isCloudAnalyzed = false,
  });

  Map<String, dynamic> toMap() {
    return {
      'detectedTitle': detectedTitle,
      'ideaDescription': ideaDescription,
      'category': category,
      'priority': priority,
      'timeline': timeline,
      'keyPoints': keyPoints,
      'actionPlan': actionPlan.map((x) => x.toMap()).toList(),
      'isCloudAnalyzed': isCloudAnalyzed,
    };
  }

  factory AIInsight.fromMap(Map<String, dynamic> map) {
    return AIInsight(
      detectedTitle: map['detectedTitle'] as String? ?? '',
      ideaDescription: map['ideaDescription'] as String? ?? '',
      category: map['category'] as String? ?? '',
      priority: map['priority'] as String? ?? 'Medium',
      timeline: map['timeline'] as String? ?? '',
      keyPoints: (map['keyPoints'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      actionPlan: (map['actionPlan'] as List<dynamic>?)
              ?.map((e) =>
                  ActionPlanItem.fromMap((e as Map).cast<String, dynamic>()))
              .toList() ??
          [],
      isCloudAnalyzed: map['isCloudAnalyzed'] as bool? ?? false,
    );
  }

  String toJson() => jsonEncode(toMap());
  factory AIInsight.fromJson(String source) =>
      AIInsight.fromMap(jsonDecode(source) as Map<String, dynamic>);
}

class AIExecutionMetadata {
  final String analysisId;
  final int version;
  final ExecutionSource source;
  final String provider;
  final String model;
  final bool consentGranted;
  final DateTime? consentTimestamp;
  final DateTime createdAt;
  final double? confidence;
  final String? failureMessage;
  final int retryCount;
  final AnalysisStatus status;

  AIExecutionMetadata({
    required this.analysisId,
    this.version = 1,
    required this.source,
    required this.provider,
    required this.model,
    required this.consentGranted,
    this.consentTimestamp,
    required this.createdAt,
    this.confidence,
    this.failureMessage,
    this.retryCount = 0,
    required this.status,
  });

  Map<String, dynamic> toMap() {
    return {
      'analysisId': analysisId,
      'version': version,
      'source': source.name,
      'provider': provider,
      'model': model,
      'consentGranted': consentGranted,
      'consentTimestamp': consentTimestamp?.toIso8601String(),
      'createdAt': createdAt.toIso8601String(),
      'confidence': confidence,
      'failureMessage': failureMessage,
      'retryCount': retryCount,
      'status': status.name,
    };
  }

  factory AIExecutionMetadata.fromMap(Map<String, dynamic> map) {
    return AIExecutionMetadata(
      analysisId: map['analysisId'] as String? ?? '',
      version: (map['version'] as num?)?.toInt() ?? 1,
      source: ExecutionSource.values.firstWhere(
        (e) => e.name == map['source'],
        orElse: () => ExecutionSource.cloud,
      ),
      provider: map['provider'] as String? ?? 'unknown',
      model: map['model'] as String? ?? 'unknown',
      consentGranted: map['consentGranted'] as bool? ?? false,
      consentTimestamp: map['consentTimestamp'] != null
          ? DateTime.tryParse(map['consentTimestamp'].toString())
          : null,
      createdAt: map['createdAt'] != null
          ? DateTime.tryParse(map['createdAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
      confidence: (map['confidence'] as num?)?.toDouble(),
      failureMessage: map['failureMessage'] as String?,
      retryCount: (map['retryCount'] as num?)?.toInt() ?? 0,
      status: AnalysisStatus.values.firstWhere(
        (e) => e.name == map['status'],
        orElse: () => AnalysisStatus.completedReviewNeeded,
      ),
    );
  }

  AIExecutionMetadata copyWith({
    String? analysisId,
    int? version,
    ExecutionSource? source,
    String? provider,
    String? model,
    bool? consentGranted,
    DateTime? consentTimestamp,
    DateTime? createdAt,
    double? confidence,
    String? failureMessage,
    int? retryCount,
    AnalysisStatus? status,
  }) {
    return AIExecutionMetadata(
      analysisId: analysisId ?? this.analysisId,
      version: version ?? this.version,
      source: source ?? this.source,
      provider: provider ?? this.provider,
      model: model ?? this.model,
      consentGranted: consentGranted ?? this.consentGranted,
      consentTimestamp: consentTimestamp ?? this.consentTimestamp,
      createdAt: createdAt ?? this.createdAt,
      confidence: confidence ?? this.confidence,
      failureMessage: failureMessage ?? this.failureMessage,
      retryCount: retryCount ?? this.retryCount,
      status: status ?? this.status,
    );
  }
}

class AnalysisProposal {
  final String id;
  final ProposalType type;
  String title;
  String description;
  TaskPriority priority;
  bool isSelected;
  bool isApproved;
  String? targetProjectId;
  DateTime? dueDate;
  String? createdEntityId;

  AnalysisProposal({
    required this.id,
    required this.type,
    required this.title,
    this.description = '',
    this.priority = TaskPriority.medium,
    this.isSelected = true,
    this.isApproved = false,
    this.targetProjectId,
    this.dueDate,
    this.createdEntityId,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'type': type.name,
      'title': title,
      'description': description,
      'priority': priority.toShortString(),
      'isSelected': isSelected,
      'isApproved': isApproved,
      'targetProjectId': targetProjectId,
      'dueDate': dueDate?.toIso8601String(),
      'createdEntityId': createdEntityId,
    };
  }

  factory AnalysisProposal.fromMap(Map<String, dynamic> map) {
    return AnalysisProposal(
      id: map['id'] as String? ?? '',
      type: ProposalType.values.firstWhere(
        (e) => e.name == map['type'],
        orElse: () => ProposalType.task,
      ),
      title: map['title'] as String? ?? '',
      description: map['description'] as String? ?? '',
      priority: TaskPriorityExtension.fromString(map['priority'] as String?),
      isSelected: map['isSelected'] as bool? ?? true,
      isApproved: map['isApproved'] as bool? ?? false,
      targetProjectId: map['targetProjectId'] as String?,
      dueDate: map['dueDate'] != null
          ? DateTime.tryParse(map['dueDate'].toString())
          : null,
      createdEntityId: map['createdEntityId'] as String?,
    );
  }

  AnalysisProposal copyWith({
    String? id,
    ProposalType? type,
    String? title,
    String? description,
    TaskPriority? priority,
    bool? isSelected,
    bool? isApproved,
    String? targetProjectId,
    DateTime? dueDate,
    String? createdEntityId,
  }) {
    return AnalysisProposal(
      id: id ?? this.id,
      type: type ?? this.type,
      title: title ?? this.title,
      description: description ?? this.description,
      priority: priority ?? this.priority,
      isSelected: isSelected ?? this.isSelected,
      isApproved: isApproved ?? this.isApproved,
      targetProjectId: targetProjectId ?? this.targetProjectId,
      dueDate: dueDate ?? this.dueDate,
      createdEntityId: createdEntityId ?? this.createdEntityId,
    );
  }
}

class AnalysisResult {
  final String id;
  final String sourceJournalId;
  final int version;
  final AIExecutionMetadata metadata;
  final String titleSuggestion;
  final String summary;
  final List<String> tags;
  final List<String> keyPoints;
  final List<String> detectedGoals;
  final List<AnalysisProposal> possibleProjects;
  final List<AnalysisProposal> suggestedTasks;
  final List<String> milestones;
  final List<String> assumptions;
  final List<String> risks;
  final List<String> clarifyingQuestions;
  final String proposedNextAction;

  AnalysisResult({
    required this.id,
    required this.sourceJournalId,
    this.version = 1,
    required this.metadata,
    required this.titleSuggestion,
    required this.summary,
    this.tags = const [],
    this.keyPoints = const [],
    this.detectedGoals = const [],
    this.possibleProjects = const [],
    this.suggestedTasks = const [],
    this.milestones = const [],
    this.assumptions = const [],
    this.risks = const [],
    this.clarifyingQuestions = const [],
    this.proposedNextAction = '',
  });

  AIInsight toAIInsight() {
    final firstProject =
        possibleProjects.isNotEmpty ? possibleProjects.first : null;
    return AIInsight(
      detectedTitle: firstProject?.title ?? titleSuggestion,
      ideaDescription: summary,
      category: tags.isNotEmpty ? tags.first : 'Personal Focus',
      priority: firstProject?.priority.toShortString().toUpperCase() ?? 'MEDIUM',
      timeline: milestones.isNotEmpty ? milestones.first : '1–2 weeks',
      keyPoints: List<String>.from(keyPoints),
      actionPlan: suggestedTasks
          .map((t) => ActionPlanItem(
                id: t.id,
                title: t.title,
                isSelected: t.isSelected,
              ))
          .toList(),
      isCloudAnalyzed: metadata.source == ExecutionSource.cloud,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'sourceJournalId': sourceJournalId,
      'version': version,
      'metadata': metadata.toMap(),
      'titleSuggestion': titleSuggestion,
      'summary': summary,
      'tags': tags,
      'keyPoints': keyPoints,
      'detectedGoals': detectedGoals,
      'possibleProjects': possibleProjects.map((e) => e.toMap()).toList(),
      'suggestedTasks': suggestedTasks.map((e) => e.toMap()).toList(),
      'milestones': milestones,
      'assumptions': assumptions,
      'risks': risks,
      'clarifyingQuestions': clarifyingQuestions,
      'proposedNextAction': proposedNextAction,
    };
  }

  factory AnalysisResult.fromMap(Map<String, dynamic> map) {
    return AnalysisResult(
      id: map['id'] as String? ?? '',
      sourceJournalId: map['sourceJournalId'] as String? ?? '',
      version: (map['version'] as num?)?.toInt() ?? 1,
      metadata: AIExecutionMetadata.fromMap(
        (map['metadata'] as Map?)?.cast<String, dynamic>() ?? {},
      ),
      titleSuggestion: map['titleSuggestion'] as String? ?? '',
      summary: map['summary'] as String? ?? '',
      tags: (map['tags'] as List<dynamic>?)?.map((e) => e.toString()).toList() ??
          [],
      keyPoints: (map['keyPoints'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      detectedGoals: (map['detectedGoals'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      possibleProjects: (map['possibleProjects'] as List<dynamic>?)
              ?.map((e) =>
                  AnalysisProposal.fromMap((e as Map).cast<String, dynamic>()))
              .toList() ??
          [],
      suggestedTasks: (map['suggestedTasks'] as List<dynamic>?)
              ?.map((e) =>
                  AnalysisProposal.fromMap((e as Map).cast<String, dynamic>()))
              .toList() ??
          [],
      milestones: (map['milestones'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      assumptions: (map['assumptions'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      risks: (map['risks'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      clarifyingQuestions: (map['clarifyingQuestions'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      proposedNextAction: map['proposedNextAction'] as String? ?? '',
    );
  }

  String toJson() => jsonEncode(toMap());
  factory AnalysisResult.fromJson(String source) =>
      AnalysisResult.fromMap(jsonDecode(source) as Map<String, dynamic>);

  AnalysisResult copyWith({
    String? id,
    String? sourceJournalId,
    int? version,
    AIExecutionMetadata? metadata,
    String? titleSuggestion,
    String? summary,
    List<String>? tags,
    List<String>? keyPoints,
    List<String>? detectedGoals,
    List<AnalysisProposal>? possibleProjects,
    List<AnalysisProposal>? suggestedTasks,
    List<String>? milestones,
    List<String>? assumptions,
    List<String>? risks,
    List<String>? clarifyingQuestions,
    String? proposedNextAction,
  }) {
    return AnalysisResult(
      id: id ?? this.id,
      sourceJournalId: sourceJournalId ?? this.sourceJournalId,
      version: version ?? this.version,
      metadata: metadata ?? this.metadata,
      titleSuggestion: titleSuggestion ?? this.titleSuggestion,
      summary: summary ?? this.summary,
      tags: tags ?? List.from(this.tags),
      keyPoints: keyPoints ?? List.from(this.keyPoints),
      detectedGoals: detectedGoals ?? List.from(this.detectedGoals),
      possibleProjects: possibleProjects ?? List.from(this.possibleProjects),
      suggestedTasks: suggestedTasks ?? List.from(this.suggestedTasks),
      milestones: milestones ?? List.from(this.milestones),
      assumptions: assumptions ?? List.from(this.assumptions),
      risks: risks ?? List.from(this.risks),
      clarifyingQuestions:
          clarifyingQuestions ?? List.from(this.clarifyingQuestions),
      proposedNextAction: proposedNextAction ?? this.proposedNextAction,
    );
  }
}

class Blueprint {
  final String id;
  final String? projectId;
  final String sourceJournalId;
  final String? sourceAnalysisId;
  final int version;
  final DateTime createdAt;
  DateTime updatedAt;
  String objective;
  List<String> scopeAndExclusions;
  List<String> exclusions;
  List<String> milestones;
  List<AnalysisProposal> proposedTasks;
  List<String> risks;
  List<String> assumptions;
  List<String> resources;
  List<String> decisions;
  List<String> openQuestions;
  Map<String, bool> approvedSections;
  bool isFullApproved;

  Blueprint({
    required this.id,
    this.projectId,
    required this.sourceJournalId,
    this.sourceAnalysisId,
    this.version = 1,
    required this.createdAt,
    required this.updatedAt,
    required this.objective,
    this.scopeAndExclusions = const [],
    this.exclusions = const [],
    this.milestones = const [],
    this.proposedTasks = const [],
    this.risks = const [],
    this.assumptions = const [],
    this.resources = const [],
    this.decisions = const [],
    this.openQuestions = const [],
    Map<String, bool>? approvedSections,
    this.isFullApproved = false,
  }) : approvedSections = approvedSections ??
            {
              'objective': false,
              'scope': false,
              'exclusions': false,
              'milestones': false,
              'tasks': false,
              'risks': false,
              'assumptions': false,
              'resources': false,
              'decisions': false,
              'openQuestions': false,
            };

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'projectId': projectId,
      'sourceJournalId': sourceJournalId,
      'sourceAnalysisId': sourceAnalysisId,
      'version': version,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
      'objective': objective,
      'scopeAndExclusions': scopeAndExclusions,
      'exclusions': exclusions,
      'milestones': milestones,
      'proposedTasks': proposedTasks.map((e) => e.toMap()).toList(),
      'risks': risks,
      'assumptions': assumptions,
      'resources': resources,
      'decisions': decisions,
      'openQuestions': openQuestions,
      'approvedSections': approvedSections,
      'isFullApproved': isFullApproved,
    };
  }

  factory Blueprint.fromMap(Map<String, dynamic> map) {
    return Blueprint(
      id: map['id'] as String? ?? '',
      projectId: map['projectId'] as String?,
      sourceJournalId: map['sourceJournalId'] as String? ?? '',
      sourceAnalysisId: map['sourceAnalysisId'] as String?,
      version: (map['version'] as num?)?.toInt() ?? 1,
      createdAt: map['createdAt'] != null
          ? DateTime.tryParse(map['createdAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
      updatedAt: map['updatedAt'] != null
          ? DateTime.tryParse(map['updatedAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
      objective: map['objective'] as String? ?? '',
      scopeAndExclusions: (map['scopeAndExclusions'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      milestones: (map['milestones'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      proposedTasks: (map['proposedTasks'] as List<dynamic>?)
              ?.map((e) =>
                  AnalysisProposal.fromMap((e as Map).cast<String, dynamic>()))
              .toList() ??
          [],
      risks: (map['risks'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      assumptions: (map['assumptions'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      resources: (map['resources'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      decisions: (map['decisions'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      approvedSections: (map['approvedSections'] as Map?)
          ?.map((k, v) => MapEntry(k.toString(), v as bool? ?? false)),
      isFullApproved: map['isFullApproved'] as bool? ?? false,
    );
  }

  String toJson() => jsonEncode(toMap());
  factory Blueprint.fromJson(String source) =>
      Blueprint.fromMap(jsonDecode(source) as Map<String, dynamic>);

  Blueprint copyWith({
    String? id,
    String? projectId,
    String? sourceJournalId,
    String? sourceAnalysisId,
    int? version,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? objective,
    List<String>? scopeAndExclusions,
    List<String>? milestones,
    List<AnalysisProposal>? proposedTasks,
    List<String>? risks,
    List<String>? assumptions,
    List<String>? resources,
    List<String>? decisions,
    Map<String, bool>? approvedSections,
    bool? isFullApproved,
  }) {
    return Blueprint(
      id: id ?? this.id,
      projectId: projectId ?? this.projectId,
      sourceJournalId: sourceJournalId ?? this.sourceJournalId,
      sourceAnalysisId: sourceAnalysisId ?? this.sourceAnalysisId,
      version: version ?? this.version,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      objective: objective ?? this.objective,
      scopeAndExclusions:
          scopeAndExclusions ?? List.from(this.scopeAndExclusions),
      milestones: milestones ?? List.from(this.milestones),
      proposedTasks: proposedTasks ?? List.from(this.proposedTasks),
      risks: risks ?? List.from(this.risks),
      assumptions: assumptions ?? List.from(this.assumptions),
      resources: resources ?? List.from(this.resources),
      decisions: decisions ?? List.from(this.decisions),
      approvedSections: approvedSections ?? Map.from(this.approvedSections),
      isFullApproved: isFullApproved ?? this.isFullApproved,
    );
  }
}

class Attachment {
  final String id;
  final String journalEntryId;
  final String fileName;
  final String localPath;
  final String mimeType;
  final int sizeBytes;
  final String? remoteUrl;
  AttachmentUploadStatus uploadStatus;
  final DateTime createdAt;

  Attachment({
    required this.id,
    required this.journalEntryId,
    required this.fileName,
    required this.localPath,
    required this.mimeType,
    required this.sizeBytes,
    this.remoteUrl,
    this.uploadStatus = AttachmentUploadStatus.pending,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'journalEntryId': journalEntryId,
      'fileName': fileName,
      'localPath': localPath,
      'mimeType': mimeType,
      'sizeBytes': sizeBytes,
      'remoteUrl': remoteUrl,
      'uploadStatus': uploadStatus.name,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory Attachment.fromMap(Map<String, dynamic> map) {
    return Attachment(
      id: map['id'] as String? ?? '',
      journalEntryId: map['journalEntryId'] as String? ?? '',
      fileName: map['fileName'] as String? ?? '',
      localPath: map['localPath'] as String? ?? '',
      mimeType: map['mimeType'] as String? ?? 'application/octet-stream',
      sizeBytes: (map['sizeBytes'] as num?)?.toInt() ?? 0,
      remoteUrl: map['remoteUrl'] as String?,
      uploadStatus: AttachmentUploadStatus.values.firstWhere(
        (e) => e.name == map['uploadStatus'],
        orElse: () => AttachmentUploadStatus.pending,
      ),
      createdAt: map['createdAt'] != null
          ? DateTime.tryParse(map['createdAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  String toJson() => jsonEncode(toMap());
  factory Attachment.fromJson(String source) =>
      Attachment.fromMap(jsonDecode(source) as Map<String, dynamic>);
}

class Decision {
  final String id;
  final String projectId;
  final String? sourceJournalId;
  final String? sourceAnalysisId;
  final String title;
  final String rationale;
  final DateTime createdAt;
  final String? authorId;
  final int version;

  Decision({
    required this.id,
    required this.projectId,
    this.sourceJournalId,
    this.sourceAnalysisId,
    required this.title,
    this.rationale = '',
    required this.createdAt,
    this.authorId,
    this.version = 1,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'projectId': projectId,
      'sourceJournalId': sourceJournalId,
      'sourceAnalysisId': sourceAnalysisId,
      'title': title,
      'rationale': rationale,
      'createdAt': createdAt.toIso8601String(),
      'authorId': authorId,
      'version': version,
    };
  }

  factory Decision.fromMap(Map<String, dynamic> map) {
    return Decision(
      id: map['id'] as String? ?? '',
      projectId: map['projectId'] as String? ?? '',
      sourceJournalId: map['sourceJournalId'] as String?,
      sourceAnalysisId: map['sourceAnalysisId'] as String?,
      title: map['title'] as String? ?? '',
      rationale: map['rationale'] as String? ?? '',
      createdAt: map['createdAt'] != null
          ? DateTime.tryParse(map['createdAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
      authorId: map['authorId'] as String?,
      version: (map['version'] as num?)?.toInt() ?? 1,
    );
  }

  String toJson() => jsonEncode(toMap());
  factory Decision.fromJson(String source) =>
      Decision.fromMap(jsonDecode(source) as Map<String, dynamic>);
}

class JournalEntry {
  final String id;
  String title;
  String content;
  final String originalCapturedText;
  final String? originalTranscription;
  final DateTime createdAt;
  DateTime updatedAt;
  int version;
  List<String> tags;
  String? linkedProjectId;
  String? linkedProjectName;
  List<String> linkedProjectIds;
  String? latestAnalysisId;
  List<String> analysisRevisions;
  bool isDraft;
  bool isVoice;
  String? audioFilePath;
  int audioDurationSeconds;
  List<Attachment> attachments;
  bool isAnalyzed;
  AIInsight? insight;
  String? workspaceId;
  String? authorId;

  JournalEntry({
    required this.id,
    required this.title,
    required this.content,
    String? originalCapturedText,
    this.originalTranscription,
    required this.createdAt,
    required this.updatedAt,
    this.version = 1,
    this.tags = const [],
    this.linkedProjectId,
    this.linkedProjectName,
    List<String>? linkedProjectIds,
    this.latestAnalysisId,
    this.analysisRevisions = const [],
    this.isDraft = false,
    this.isVoice = false,
    this.audioFilePath,
    this.audioDurationSeconds = 0,
    this.attachments = const [],
    this.isAnalyzed = false,
    this.insight,
    this.workspaceId,
    this.authorId,
  })  : originalCapturedText = originalCapturedText ?? content,
        linkedProjectIds = linkedProjectIds ??
            (linkedProjectId != null ? [linkedProjectId] : []);

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'content': content,
      'originalCapturedText': originalCapturedText,
      'originalTranscription': originalTranscription,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
      'version': version,
      'tags': tags,
      'linkedProjectId': linkedProjectId,
      'linkedProjectName': linkedProjectName,
      'linkedProjectIds': linkedProjectIds,
      'latestAnalysisId': latestAnalysisId,
      'analysisRevisions': analysisRevisions,
      'isDraft': isDraft,
      'isVoice': isVoice,
      'audioFilePath': audioFilePath,
      'audioDurationSeconds': audioDurationSeconds,
      'attachments': attachments.map((a) => a.toMap()).toList(),
      'isAnalyzed': isAnalyzed,
      'insight': insight?.toMap(),
      'workspaceId': workspaceId,
      'authorId': authorId,
    };
  }

  factory JournalEntry.fromMap(Map<String, dynamic> map) {
    final contentText = map['content'] as String? ?? '';
    final linkedProjId = map['linkedProjectId'] as String?;
    return JournalEntry(
      id: map['id'] as String? ?? '',
      title: map['title'] as String? ?? '',
      content: contentText,
      originalCapturedText:
          map['originalCapturedText'] as String? ?? contentText,
      originalTranscription: map['originalTranscription'] as String?,
      createdAt: map['createdAt'] != null
          ? DateTime.tryParse(map['createdAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
      updatedAt: map['updatedAt'] != null
          ? DateTime.tryParse(map['updatedAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
      version: (map['version'] as num?)?.toInt() ?? 1,
      tags: (map['tags'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      linkedProjectId: linkedProjId,
      linkedProjectName: map['linkedProjectName'] as String?,
      linkedProjectIds: (map['linkedProjectIds'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          (linkedProjId != null ? [linkedProjId] : []),
      latestAnalysisId: map['latestAnalysisId'] as String?,
      analysisRevisions: (map['analysisRevisions'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      isDraft: map['isDraft'] as bool? ?? false,
      isVoice: map['isVoice'] as bool? ?? false,
      audioFilePath: map['audioFilePath'] as String?,
      audioDurationSeconds:
          (map['audioDurationSeconds'] as num?)?.toInt() ?? 0,
      attachments: (map['attachments'] as List<dynamic>?)
              ?.map(
                  (e) => Attachment.fromMap((e as Map).cast<String, dynamic>()))
              .toList() ??
          [],
      isAnalyzed: map['isAnalyzed'] as bool? ?? false,
      insight: map['insight'] != null
          ? AIInsight.fromMap(
              (map['insight'] as Map).cast<String, dynamic>(),
            )
          : null,
      workspaceId: map['workspaceId'] as String?,
      authorId: map['authorId'] as String?,
    );
  }

  String toJson() => jsonEncode(toMap());
  factory JournalEntry.fromJson(String source) =>
      JournalEntry.fromMap(jsonDecode(source) as Map<String, dynamic>);

  JournalEntry copyWith({
    String? id,
    String? title,
    String? content,
    String? originalCapturedText,
    String? originalTranscription,
    DateTime? createdAt,
    DateTime? updatedAt,
    int? version,
    List<String>? tags,
    String? linkedProjectId,
    String? linkedProjectName,
    List<String>? linkedProjectIds,
    String? latestAnalysisId,
    List<String>? analysisRevisions,
    bool? isDraft,
    bool? isVoice,
    String? audioFilePath,
    int? audioDurationSeconds,
    List<Attachment>? attachments,
    bool? isAnalyzed,
    AIInsight? insight,
    String? workspaceId,
    String? authorId,
  }) {
    return JournalEntry(
      id: id ?? this.id,
      title: title ?? this.title,
      content: content ?? this.content,
      originalCapturedText:
          originalCapturedText ?? this.originalCapturedText,
      originalTranscription:
          originalTranscription ?? this.originalTranscription,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      version: version ?? this.version,
      tags: tags ?? List.from(this.tags),
      linkedProjectId: linkedProjectId ?? this.linkedProjectId,
      linkedProjectName: linkedProjectName ?? this.linkedProjectName,
      linkedProjectIds: linkedProjectIds ?? List.from(this.linkedProjectIds),
      latestAnalysisId: latestAnalysisId ?? this.latestAnalysisId,
      analysisRevisions:
          analysisRevisions ?? List.from(this.analysisRevisions),
      isDraft: isDraft ?? this.isDraft,
      isVoice: isVoice ?? this.isVoice,
      audioFilePath: audioFilePath ?? this.audioFilePath,
      audioDurationSeconds:
          audioDurationSeconds ?? this.audioDurationSeconds,
      attachments: attachments ?? List.from(this.attachments),
      isAnalyzed: isAnalyzed ?? this.isAnalyzed,
      insight: insight ?? this.insight,
      workspaceId: workspaceId ?? this.workspaceId,
      authorId: authorId ?? this.authorId,
    );
  }
}

class TaskItem {
  final String id;
  String title;
  String? description;
  bool isCompleted;
  TaskPriority priority;
  DateTime? dueDate;
  String? projectId;
  String? projectName;
  String? sourceJournalId;
  String? sourceAnalysisId;
  String? assignee;
  String? assigneeId;
  List<String> subtasks;
  int version;
  DateTime updatedAt;
  String? workspaceId;

  TaskItem({
    required this.id,
    required this.title,
    this.description,
    this.isCompleted = false,
    this.priority = TaskPriority.medium,
    this.dueDate,
    this.projectId,
    this.projectName,
    this.sourceJournalId,
    this.sourceAnalysisId,
    this.assignee,
    this.assigneeId,
    this.subtasks = const [],
    this.version = 1,
    DateTime? updatedAt,
    this.workspaceId,
  }) : updatedAt = updatedAt ?? DateTime.now();

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'isCompleted': isCompleted,
      'priority': priority.toShortString(),
      'dueDate': dueDate?.toIso8601String(),
      'projectId': projectId,
      'projectName': projectName,
      'sourceJournalId': sourceJournalId,
      'sourceAnalysisId': sourceAnalysisId,
      'assignee': assignee,
      'assigneeId': assigneeId,
      'subtasks': subtasks,
      'version': version,
      'updatedAt': updatedAt.toIso8601String(),
      'workspaceId': workspaceId,
    };
  }

  factory TaskItem.fromMap(Map<String, dynamic> map) {
    return TaskItem(
      id: map['id'] as String? ?? '',
      title: map['title'] as String? ?? '',
      description: map['description'] as String?,
      isCompleted: map['isCompleted'] as bool? ?? false,
      priority: TaskPriorityExtension.fromString(map['priority'] as String?),
      dueDate: map['dueDate'] != null
          ? DateTime.tryParse(map['dueDate'].toString())
          : null,
      projectId: map['projectId'] as String?,
      projectName: map['projectName'] as String?,
      sourceJournalId: map['sourceJournalId'] as String?,
      sourceAnalysisId: map['sourceAnalysisId'] as String?,
      assignee: map['assignee'] as String?,
      assigneeId: map['assigneeId'] as String?,
      subtasks: (map['subtasks'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      version: (map['version'] as num?)?.toInt() ?? 1,
      updatedAt: map['updatedAt'] != null
          ? DateTime.tryParse(map['updatedAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
      workspaceId: map['workspaceId'] as String?,
    );
  }

  String toJson() => jsonEncode(toMap());
  factory TaskItem.fromJson(String source) =>
      TaskItem.fromMap(jsonDecode(source) as Map<String, dynamic>);

  TaskItem copyWith({
    String? id,
    String? title,
    String? description,
    bool? isCompleted,
    TaskPriority? priority,
    DateTime? dueDate,
    String? projectId,
    String? projectName,
    String? sourceJournalId,
    String? sourceAnalysisId,
    String? assignee,
    String? assigneeId,
    List<String>? subtasks,
    int? version,
    DateTime? updatedAt,
    String? workspaceId,
  }) {
    return TaskItem(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      isCompleted: isCompleted ?? this.isCompleted,
      priority: priority ?? this.priority,
      dueDate: dueDate ?? this.dueDate,
      projectId: projectId ?? this.projectId,
      projectName: projectName ?? this.projectName,
      sourceJournalId: sourceJournalId ?? this.sourceJournalId,
      sourceAnalysisId: sourceAnalysisId ?? this.sourceAnalysisId,
      assignee: assignee ?? this.assignee,
      assigneeId: assigneeId ?? this.assigneeId,
      subtasks: subtasks ?? List.from(this.subtasks),
      version: version ?? this.version,
      updatedAt: updatedAt ?? this.updatedAt,
      workspaceId: workspaceId ?? this.workspaceId,
    );
  }
}

class Project {
  final String id;
  String name;
  String category;
  String description;
  double progress;
  TaskPriority priority;
  String nextMilestone;
  DateTime? dueDate;
  int colorValue;
  String iconName;
  int memberCount;
  List<String> decisions;
  bool isArchived;
  String? sourceJournalId;
  String? sourceAnalysisId;
  List<String> linkedJournalIds;
  String? latestBlueprintId;
  int version;
  DateTime updatedAt;
  String? ownerId;
  String? workspaceId;

  Project({
    required this.id,
    required this.name,
    required this.category,
    required this.description,
    this.progress = 0.0,
    this.priority = TaskPriority.medium,
    required this.nextMilestone,
    this.dueDate,
    required this.colorValue,
    required this.iconName,
    this.memberCount = 1,
    this.decisions = const [],
    this.isArchived = false,
    this.sourceJournalId,
    this.sourceAnalysisId,
    List<String>? linkedJournalIds,
    this.latestBlueprintId,
    this.version = 1,
    DateTime? updatedAt,
    this.ownerId,
    this.workspaceId,
  })  : linkedJournalIds = linkedJournalIds ??
            (sourceJournalId != null ? [sourceJournalId] : []),
        updatedAt = updatedAt ?? DateTime.now();

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'category': category,
      'description': description,
      'progress': progress,
      'priority': priority.toShortString(),
      'nextMilestone': nextMilestone,
      'dueDate': dueDate?.toIso8601String(),
      'colorValue': colorValue,
      'iconName': iconName,
      'memberCount': memberCount,
      'decisions': decisions,
      'isArchived': isArchived,
      'sourceJournalId': sourceJournalId,
      'sourceAnalysisId': sourceAnalysisId,
      'linkedJournalIds': linkedJournalIds,
      'latestBlueprintId': latestBlueprintId,
      'version': version,
      'updatedAt': updatedAt.toIso8601String(),
      'ownerId': ownerId,
      'workspaceId': workspaceId,
    };
  }

  factory Project.fromMap(Map<String, dynamic> map) {
    final srcJournal = map['sourceJournalId'] as String?;
    return Project(
      id: map['id'] as String? ?? '',
      name: map['name'] as String? ?? '',
      category: map['category'] as String? ?? '',
      description: map['description'] as String? ?? '',
      progress: (map['progress'] as num?)?.toDouble() ?? 0.0,
      priority: TaskPriorityExtension.fromString(map['priority'] as String?),
      nextMilestone: map['nextMilestone'] as String? ?? '',
      dueDate: map['dueDate'] != null
          ? DateTime.tryParse(map['dueDate'].toString())
          : null,
      colorValue: (map['colorValue'] as num?)?.toInt() ?? 0xFF7655E8,
      iconName: map['iconName'] as String? ?? 'sparkles',
      memberCount: (map['memberCount'] as num?)?.toInt() ?? 1,
      decisions: (map['decisions'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      isArchived: map['isArchived'] as bool? ?? false,
      sourceJournalId: srcJournal,
      sourceAnalysisId: map['sourceAnalysisId'] as String?,
      linkedJournalIds: (map['linkedJournalIds'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          (srcJournal != null ? [srcJournal] : []),
      latestBlueprintId: map['latestBlueprintId'] as String?,
      version: (map['version'] as num?)?.toInt() ?? 1,
      updatedAt: map['updatedAt'] != null
          ? DateTime.tryParse(map['updatedAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
      ownerId: map['ownerId'] as String?,
      workspaceId: map['workspaceId'] as String?,
    );
  }

  String toJson() => jsonEncode(toMap());
  factory Project.fromJson(String source) =>
      Project.fromMap(jsonDecode(source) as Map<String, dynamic>);

  Project copyWith({
    String? id,
    String? name,
    String? category,
    String? description,
    double? progress,
    TaskPriority? priority,
    String? nextMilestone,
    DateTime? dueDate,
    int? colorValue,
    String? iconName,
    int? memberCount,
    List<String>? decisions,
    bool? isArchived,
    String? sourceJournalId,
    String? sourceAnalysisId,
    List<String>? linkedJournalIds,
    String? latestBlueprintId,
    int? version,
    DateTime? updatedAt,
    String? ownerId,
    String? workspaceId,
  }) {
    return Project(
      id: id ?? this.id,
      name: name ?? this.name,
      category: category ?? this.category,
      description: description ?? this.description,
      progress: progress ?? this.progress,
      priority: priority ?? this.priority,
      nextMilestone: nextMilestone ?? this.nextMilestone,
      dueDate: dueDate ?? this.dueDate,
      colorValue: colorValue ?? this.colorValue,
      iconName: iconName ?? this.iconName,
      memberCount: memberCount ?? this.memberCount,
      decisions: decisions ?? List.from(this.decisions),
      isArchived: isArchived ?? this.isArchived,
      sourceJournalId: sourceJournalId ?? this.sourceJournalId,
      sourceAnalysisId: sourceAnalysisId ?? this.sourceAnalysisId,
      linkedJournalIds: linkedJournalIds ?? List.from(this.linkedJournalIds),
      latestBlueprintId: latestBlueprintId ?? this.latestBlueprintId,
      version: version ?? this.version,
      updatedAt: updatedAt ?? this.updatedAt,
      ownerId: ownerId ?? this.ownerId,
      workspaceId: workspaceId ?? this.workspaceId,
    );
  }
}

class TeamMember {
  final String id;
  final String? uid;
  final String name;
  final String? email;
  final String role;
  final WorkspaceRole workspaceRole;
  final String avatarUrl;
  final int colorValue;

  TeamMember({
    required this.id,
    this.uid,
    required this.name,
    this.email,
    required this.role,
    WorkspaceRole? workspaceRole,
    required this.avatarUrl,
    required this.colorValue,
  }) : workspaceRole = workspaceRole ?? WorkspaceRolePermissions.fromString(role);

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'uid': uid,
      'name': name,
      'email': email,
      'role': role,
      'workspaceRole': workspaceRole.toShortString(),
      'avatarUrl': avatarUrl,
      'colorValue': colorValue,
    };
  }

  factory TeamMember.fromMap(Map<String, dynamic> map) {
    final roleStr = map['role'] as String? ?? 'Member';
    return TeamMember(
      id: map['id'] as String? ?? '',
      uid: map['uid'] as String?,
      name: map['name'] as String? ?? '',
      email: map['email'] as String?,
      role: roleStr,
      workspaceRole: map['workspaceRole'] != null
          ? WorkspaceRolePermissions.fromString(map['workspaceRole'] as String?)
          : WorkspaceRolePermissions.fromString(roleStr),
      avatarUrl: map['avatarUrl'] as String? ?? '',
      colorValue: (map['colorValue'] as num?)?.toInt() ?? 0xFF7655E8,
    );
  }

  String toJson() => jsonEncode(toMap());
  factory TeamMember.fromJson(String source) =>
      TeamMember.fromMap(jsonDecode(source) as Map<String, dynamic>);
}

class TeamMessage {
  final String id;
  final String? workspaceId;
  final String? authorId;
  final String sender;
  final String message;
  final DateTime timestamp;
  final bool isFromMargo;
  final bool isMargoProposal;
  final String? proposalId;
  final List<String>? suggestions;

  TeamMessage({
    required this.id,
    this.workspaceId,
    this.authorId,
    required this.sender,
    required this.message,
    required this.timestamp,
    this.isFromMargo = false,
    this.isMargoProposal = false,
    this.proposalId,
    this.suggestions,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'workspaceId': workspaceId,
      'authorId': authorId,
      'sender': sender,
      'message': message,
      'timestamp': timestamp.toIso8601String(),
      'isFromMargo': isFromMargo,
      'isMargoProposal': isMargoProposal,
      'proposalId': proposalId,
      'suggestions': suggestions,
    };
  }

  factory TeamMessage.fromMap(Map<String, dynamic> map) {
    return TeamMessage(
      id: map['id'] as String? ?? '',
      workspaceId: map['workspaceId'] as String?,
      authorId: map['authorId'] as String?,
      sender: map['sender'] as String? ?? '',
      message: map['message'] as String? ?? '',
      timestamp: map['timestamp'] != null
          ? DateTime.tryParse(map['timestamp'].toString()) ?? DateTime.now()
          : DateTime.now(),
      isFromMargo: map['isFromMargo'] as bool? ?? false,
      isMargoProposal:
          map['isMargoProposal'] as bool? ?? (map['isFromMargo'] as bool? ?? false),
      proposalId: map['proposalId'] as String?,
      suggestions: (map['suggestions'] as List<dynamic>?)
          ?.map((e) => e.toString())
          .toList(),
    );
  }

  String toJson() => jsonEncode(toMap());
  factory TeamMessage.fromJson(String source) =>
      TeamMessage.fromMap(jsonDecode(source) as Map<String, dynamic>);
}

class Workspace {
  final String id;
  String name;
  final bool isPersonal;
  final String ownerId;
  final DateTime createdAt;
  DateTime updatedAt;

  Workspace({
    required this.id,
    required this.name,
    this.isPersonal = true,
    required this.ownerId,
    required this.createdAt,
    required this.updatedAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'isPersonal': isPersonal,
      'ownerId': ownerId,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  factory Workspace.fromMap(Map<String, dynamic> map) {
    return Workspace(
      id: map['id'] as String? ?? '',
      name: map['name'] as String? ?? 'Workspace',
      isPersonal: map['isPersonal'] as bool? ?? true,
      ownerId: map['ownerId'] as String? ?? '',
      createdAt: map['createdAt'] != null
          ? DateTime.tryParse(map['createdAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
      updatedAt: map['updatedAt'] != null
          ? DateTime.tryParse(map['updatedAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}

class WorkspaceInvitation {
  final String id;
  final String workspaceId;
  final String email;
  final WorkspaceRole role;
  final String invitedBy;
  String status; // pending, accepted, declined
  final DateTime createdAt;

  WorkspaceInvitation({
    required this.id,
    required this.workspaceId,
    required this.email,
    required this.role,
    required this.invitedBy,
    this.status = 'pending',
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'workspaceId': workspaceId,
      'email': email,
      'role': role.toShortString(),
      'invitedBy': invitedBy,
      'status': status,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory WorkspaceInvitation.fromMap(Map<String, dynamic> map) {
    return WorkspaceInvitation(
      id: map['id'] as String? ?? '',
      workspaceId: map['workspaceId'] as String? ?? '',
      email: map['email'] as String? ?? '',
      role: WorkspaceRolePermissions.fromString(map['role'] as String?),
      invitedBy: map['invitedBy'] as String? ?? '',
      status: map['status'] as String? ?? 'pending',
      createdAt: map['createdAt'] != null
          ? DateTime.tryParse(map['createdAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}

class CollaborationActivity {
  final String id;
  final String workspaceId;
  final String actorId;
  final String actorName;
  final String action;
  final String targetType;
  final String targetId;
  final DateTime timestamp;

  CollaborationActivity({
    required this.id,
    required this.workspaceId,
    required this.actorId,
    required this.actorName,
    required this.action,
    required this.targetType,
    required this.targetId,
    required this.timestamp,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'workspaceId': workspaceId,
      'actorId': actorId,
      'actorName': actorName,
      'action': action,
      'targetType': targetType,
      'targetId': targetId,
      'timestamp': timestamp.toIso8601String(),
    };
  }

  factory CollaborationActivity.fromMap(Map<String, dynamic> map) {
    return CollaborationActivity(
      id: map['id'] as String? ?? '',
      workspaceId: map['workspaceId'] as String? ?? '',
      actorId: map['actorId'] as String? ?? '',
      actorName: map['actorName'] as String? ?? '',
      action: map['action'] as String? ?? '',
      targetType: map['targetType'] as String? ?? '',
      targetId: map['targetId'] as String? ?? '',
      timestamp: map['timestamp'] != null
          ? DateTime.tryParse(map['timestamp'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}

class NotificationItem {
  final String id;
  final String title;
  final String subtitle;
  final String timeAgo;
  final String type;
  bool isRead;

  NotificationItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.timeAgo,
    required this.type,
    this.isRead = false,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'subtitle': subtitle,
      'timeAgo': timeAgo,
      'type': type,
      'isRead': isRead,
    };
  }

  factory NotificationItem.fromMap(Map<String, dynamic> map) {
    return NotificationItem(
      id: map['id'] as String? ?? '',
      title: map['title'] as String? ?? '',
      subtitle: map['subtitle'] as String? ?? '',
      timeAgo: map['timeAgo'] as String? ?? '',
      type: map['type'] as String? ?? '',
      isRead: map['isRead'] as bool? ?? false,
    );
  }

  String toJson() => jsonEncode(toMap());
  factory NotificationItem.fromJson(String source) =>
      NotificationItem.fromMap(jsonDecode(source) as Map<String, dynamic>);
}

/// Offline mutation queue model for reliable background synchronization.
class SyncOperation {
  final String id;
  final String idempotencyKey;
  final String entityType; // 'journal', 'project', 'task', 'analysis', 'blueprint', 'attachment', 'decision'
  final String entityId;
  final String action; // 'create', 'update', 'delete'
  final Map<String, dynamic> payload;
  final int entityVersion;
  final DateTime entityUpdatedAt;
  final DateTime timestamp;
  int retryCount;
  DateTime? nextRetryAt;
  String? lastError;
  String status; // 'pending', 'syncing', 'failed', 'completed'

  SyncOperation({
    required this.id,
    String? idempotencyKey,
    required this.entityType,
    required this.entityId,
    required this.action,
    required this.payload,
    this.entityVersion = 1,
    DateTime? entityUpdatedAt,
    required this.timestamp,
    this.retryCount = 0,
    this.nextRetryAt,
    this.lastError,
    this.status = 'pending',
  })  : idempotencyKey = idempotencyKey ?? '${entityType}_${entityId}_${action}_v$entityVersion',
        entityUpdatedAt = entityUpdatedAt ?? timestamp;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'idempotencyKey': idempotencyKey,
      'entityType': entityType,
      'entityId': entityId,
      'action': action,
      'payload': payload,
      'entityVersion': entityVersion,
      'entityUpdatedAt': entityUpdatedAt.toIso8601String(),
      'timestamp': timestamp.toIso8601String(),
      'retryCount': retryCount,
      'nextRetryAt': nextRetryAt?.toIso8601String(),
      'lastError': lastError,
      'status': status,
    };
  }

  factory SyncOperation.fromMap(Map<String, dynamic> map) {
    final ts = map['timestamp'] != null
        ? DateTime.tryParse(map['timestamp'].toString()) ?? DateTime.now()
        : DateTime.now();
    return SyncOperation(
      id: map['id'] as String? ?? '',
      idempotencyKey: map['idempotencyKey'] as String?,
      entityType: map['entityType'] as String? ?? '',
      entityId: map['entityId'] as String? ?? '',
      action: map['action'] as String? ?? '',
      payload:
          (map['payload'] as Map<dynamic, dynamic>?)?.cast<String, dynamic>() ??
              {},
      entityVersion: (map['entityVersion'] as num?)?.toInt() ?? 1,
      entityUpdatedAt: map['entityUpdatedAt'] != null
          ? DateTime.tryParse(map['entityUpdatedAt'].toString()) ?? ts
          : ts,
      timestamp: ts,
      retryCount: (map['retryCount'] as num?)?.toInt() ?? 0,
      nextRetryAt: map['nextRetryAt'] != null
          ? DateTime.tryParse(map['nextRetryAt'].toString())
          : null,
      lastError: map['lastError'] as String?,
      status: map['status'] as String? ?? 'pending',
    );
  }

  String toJson() => jsonEncode(toMap());
  factory SyncOperation.fromJson(String source) =>
      SyncOperation.fromMap(jsonDecode(source) as Map<String, dynamic>);
}
