import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../../core/models/models.dart';
import '../../core/services/inference_service.dart';
import '../../core/services/state_service.dart';
import '../../core/services/workspace_service.dart';
import '../../theme/colors.dart';
import '../../theme/typography.dart';
import '../../theme/spacing.dart';
import '../../shared/components/empty_state.dart';

class TeamsScreen extends StatefulWidget {
  final VoidCallback onInviteTap;

  const TeamsScreen({super.key, required this.onInviteTap});

  @override
  State<TeamsScreen> createState() => _TeamsScreenState();
}

class _TeamsScreenState extends State<TeamsScreen>
    with SingleTickerProviderStateMixin {
  static const _uuid = Uuid();
  late TabController _tabController;
  final TextEditingController _chatController = TextEditingController();
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _chatController.dispose();
    super.dispose();
  }

  Future<void> _sendChatMessage() async {
    final text = _chatController.text.trim();
    if (text.isEmpty) return;

    final workspace = WorkspaceService.instance;
    try {
      await StateService.instance.addTeamMessage(
        TeamMessage(
          id: 'msg_${_uuid.v4()}',
          workspaceId: workspace.activeWorkspace?.id,
          authorId: workspace.currentUserId,
          sender: workspace.currentUserName,
          message: text,
          timestamp: DateTime.now(),
          isFromMargo: false,
          isMargoProposal: false,
        ),
      );
      workspace.recordActivity(
        action: 'posted a discussion message',
        targetType: 'message',
        targetId: workspace.activeWorkspace?.id ?? 'local',
      );
      _chatController.clear();
      if (mounted) setState(() => _errorMessage = null);
    } catch (e) {
      if (mounted) setState(() => _errorMessage = e.toString());
    }
  }

  Future<void> _summarizeSpace(
    BuildContext context,
    String spaceName,
    StateService state,
  ) async {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );
    try {
      final res = await InferenceService.instance.summarizeSpace(
        spaceName: spaceName,
        journals: state.journalEntries,
        tasks: state.tasks,
        decisions: state.decisions,
      );
      if (!context.mounted) return;
      Navigator.pop(context);
      await showModalBottomSheet<void>(
        context: context,
        backgroundColor: MarginColors.surface,
        isScrollControlled: true,
        builder: (ctx) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  res.isAiGenerated
                      ? 'Workspace summary (Cloud AI)'
                      : 'Workspace digest (Local)',
                  style: MarginTypography.headingSmall,
                ),
                const SizedBox(height: 10),
                SelectableText(res.summary, style: MarginTypography.bodyMedium),
              ],
            ),
          ),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not summarize space: $e')),
      );
    }
  }

  Future<void> _createSharedWorkspaceDialog() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: MarginColors.surface,
        title: Text(
          'Create Shared Workspace',
          style: MarginTypography.headingSmall,
        ),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'e.g. Studio Team'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Create'),
          ),
        ],
      ),
    );
    if (name != null && name.isNotEmpty) {
      try {
        await WorkspaceService.instance.createSharedWorkspace(name);
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Could not create a shared workspace. Sign in and check your connection.',
              ),
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        StateService.instance,
        WorkspaceService.instance,
      ]),
      builder: (context, _) {
        final state = StateService.instance;
        final workspace = WorkspaceService.instance;
        final role = workspace.currentRole;
        final activeWs = workspace.activeWorkspace;

        return Scaffold(
          backgroundColor: MarginColors.background,
          appBar: AppBar(
            backgroundColor: MarginColors.background,
            title: Text(
              activeWs?.name ?? 'Collaboration',
              style: MarginTypography.headingMedium,
            ),
            actions: [
              IconButton(
                icon: const Icon(
                  Icons.summarize_outlined,
                  color: MarginColors.textSecondary,
                ),
                tooltip: 'Summarize space',
                onPressed: () => _summarizeSpace(
                  context,
                  activeWs?.name ?? 'Workspace',
                  state,
                ),
              ),
              IconButton(
                icon: const Icon(
                  Icons.add_business_outlined,
                  color: MarginColors.textSecondary,
                ),
                tooltip: 'New Shared Workspace',
                onPressed: _createSharedWorkspaceDialog,
              ),
              if (role.canInvite)
                IconButton(
                  icon: const Icon(
                    Icons.person_add_outlined,
                    color: MarginColors.lavender,
                  ),
                  tooltip: 'Invite Members',
                  onPressed: widget.onInviteTap,
                ),
              const SizedBox(width: 8),
            ],
            bottom: TabBar(
              controller: _tabController,
              indicatorColor: MarginColors.lavender,
              labelColor: MarginColors.lavender,
              unselectedLabelColor: MarginColors.textMuted,
              labelStyle: MarginTypography.chip,
              tabs: const [
                Tab(text: 'Discussion'),
                Tab(text: 'Members & Roles'),
                Tab(text: 'Activity'),
              ],
            ),
          ),
          body: TabBarView(
            controller: _tabController,
            children: [
              // 1. Discussion Tab
              Column(
                children: [
                  if (_errorMessage != null)
                    Container(
                      margin: const EdgeInsets.all(12),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: MarginColors.error.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        _errorMessage!,
                        style: MarginTypography.caption,
                      ),
                    ),
                  Container(
                    margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: MarginColors.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: MarginColors.border),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          activeWs?.isPersonal == false
                              ? Icons.groups_rounded
                              : Icons.person_outline_rounded,
                          size: 18,
                          color: MarginColors.lavender,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Role: ${role.name.toUpperCase()} • ${workspace.isAuthenticated ? 'Cloud Synced' : 'Local Workspace (Sign in to sync)'}',
                            style: MarginTypography.caption,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: state.teamMessages.isEmpty
                        ? const Padding(
                            padding: EdgeInsets.all(24),
                            child: EmptyStateWidget(
                              type: EmptyStateType.quiet,
                              title: 'No workspace messages yet',
                              description: 'Start a discussion or invite collaborators with role-based permissions.',
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.all(16),
                            itemCount: state.teamMessages.length,
                            itemBuilder: (ctx, i) {
                              final msg = state.teamMessages[i];
                              final isMargo =
                                  msg.isFromMargo || msg.isMargoProposal;
                              return Container(
                                margin: const EdgeInsets.only(bottom: 10),
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: isMargo
                                      ? MarginColors.elevated
                                      : MarginColors.surface,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: isMargo
                                        ? MarginColors.lavender.withValues(
                                            alpha: 0.45,
                                          )
                                        : MarginColors.border,
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Text(
                                          msg.sender,
                                          style:
                                              MarginTypography.bodyMediumBold,
                                        ),
                                        if (isMargo) ...[
                                          const SizedBox(width: 8),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: MarginColors.lavender
                                                  .withValues(alpha: 0.16),
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              'Margo Proposal',
                                              style: MarginTypography.caption
                                                  .copyWith(
                                                    color:
                                                        MarginColors.lavender,
                                                    fontSize: 10,
                                                  ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      msg.message,
                                      style: MarginTypography.bodyMedium,
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
                  if (role.canEdit)
                    Container(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                      decoration: const BoxDecoration(
                        color: MarginColors.surface,
                        border: Border(
                          top: BorderSide(color: MarginColors.border),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _chatController,
                              decoration: const InputDecoration(
                                hintText: 'Write a message...',
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          IconButton.filled(
                            onPressed: _sendChatMessage,
                            style: IconButton.styleFrom(
                              backgroundColor: MarginColors.lavender,
                              foregroundColor: MarginColors.background,
                            ),
                            icon: const Icon(Icons.send_rounded, size: 18),
                          ),
                        ],
                      ),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.all(14),
                      color: MarginColors.surface,
                      child: Text(
                        'Viewer role: read-only access.',
                        textAlign: TextAlign.center,
                        style: MarginTypography.caption,
                      ),
                    ),
                ],
              ),

              // 2. Members & Invitations Tab
              ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    'Workspace Members',
                    style: MarginTypography.headingSmall,
                  ),
                  const SizedBox(height: 10),
                  if (state.teamMembers.isEmpty)
                    ListTile(
                      tileColor: MarginColors.surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: MarginRadii.cardRadius,
                      ),
                      leading: const CircleAvatar(
                        backgroundColor: MarginColors.lavender,
                        child: Icon(
                          Icons.person,
                          color: MarginColors.background,
                        ),
                      ),
                      title: Text(workspace.currentUserName),
                      subtitle: Text('Role: ${role.name}'),
                    )
                  else
                    ...state.teamMembers.map(
                      (m) => ListTile(
                        title: Text(m.name),
                        subtitle: Text(m.workspaceRole.name),
                      ),
                    ),
                  const SizedBox(height: 20),
                  Text(
                    'Pending Invitations',
                    style: MarginTypography.headingSmall,
                  ),
                  const SizedBox(height: 10),
                  if (workspace.invitations.isEmpty)
                    Text(
                      'No pending invitations.',
                      style: MarginTypography.bodySmall,
                    )
                  else
                    ...workspace.invitations.map(
                      (inv) => ListTile(
                        tileColor: MarginColors.surface,
                        title: Text(inv.email),
                        subtitle: Text('${inv.role.name} • ${inv.status}'),
                      ),
                    ),
                ],
              ),

              // 3. Collaboration Activity History Tab
              workspace.activities.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: EmptyStateWidget(
                          type: EmptyStateType.quiet,
                          title: 'No activity recorded yet',
                          description: 'Actions taken across projects, blueprints, and discussions appear here.',
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: workspace.activities.length,
                      itemBuilder: (ctx, i) {
                        final act = workspace.activities[i];
                        return ListTile(
                          leading: const Icon(
                            Icons.history_rounded,
                            color: MarginColors.lavender,
                          ),
                          title: Text(
                            '${act.actorName} ${act.action}',
                            style: MarginTypography.bodyMedium,
                          ),
                          subtitle: Text(
                            '${act.targetType} • ${act.timestamp.toLocal()}',
                            style: MarginTypography.caption,
                          ),
                        );
                      },
                    ),
            ],
          ),
        );
      },
    );
  }
}
