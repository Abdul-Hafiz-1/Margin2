import 'package:flutter/material.dart';

import '../../core/ai/local_llm_bridge.dart';
import '../../core/config/firebase_runtime_config.dart';
import '../../core/models/models.dart';
import '../../core/services/app_preferences.dart';
import '../../core/services/audio_capture_service.dart';
import '../../core/services/inference_service.dart';
import '../../core/services/local_stt_bridge.dart';
import '../../core/services/state_service.dart';
import '../../core/services/sync_engine.dart';
import '../../core/services/workspace_service.dart';
import '../../shared/components/margin_ui.dart';
import '../../theme/colors.dart';
import '../../theme/typography.dart';

class SettingsScreen extends StatefulWidget {
  final VoidCallback onShowCelebration;
  final VoidCallback? onSignIn;

  const SettingsScreen({
    super.key,
    required this.onShowCelebration,
    this.onSignIn,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final DeviceLocalAudioTranscriptionProvider _localStt =
      DeviceLocalAudioTranscriptionProvider();
  LocalTranscriptionAvailability? _localSttCap;
  bool _downloadingLocalStt = false;
  LocalSttProgress? _localSttProgress;

  LocalLlmCapability? _localLlmCap;
  bool _downloadingLocalLlm = false;
  LocalLlmProgress? _localLlmProgress;

  @override
  void initState() {
    super.initState();
    _refreshLocalStt();
  }

  Future<void> _refreshLocalStt() async {
    final cap = await _localStt.checkAvailability();
    final llmCap = await LocalLlmBridge.checkCapability();
    if (mounted) {
      setState(() {
        _localSttCap = cap;
        _localLlmCap = llmCap;
      });
    }
  }

  Future<void> _downloadLocalLlm() async {
    setState(() {
      _downloadingLocalLlm = true;
      _localLlmProgress = const LocalLlmProgress(
        stage: 'downloading',
        detail: 'Starting ~220 MB SmolLM2-360M local AI download...',
      );
    });
    try {
      await LocalLlmBridge.prepareModel(
        onProgress: (p) {
          if (mounted) setState(() => _localLlmProgress = p);
        },
      );
      await InferenceService.instance.refreshCapabilities();
      await _refreshLocalStt();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Local AI model (SmolLM2-360M) installed. Thought analysis now works offline.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not download local AI model: $e')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _downloadingLocalLlm = false;
          _localLlmProgress = null;
        });
      }
    }
  }

  Future<void> _downloadLocalStt() async {
    setState(() {
      _downloadingLocalStt = true;
      _localSttProgress = const LocalSttProgress(
        stage: 'downloading',
        detail: 'Starting ~75 MB Whisper Tiny English download...',
      );
    });
    try {
      await _localStt.prepareModel(
        onProgress: (p) {
          if (mounted) setState(() => _localSttProgress = p);
        },
      );
      await _refreshLocalStt();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Offline English speech model installed. Voice transcription now works without internet.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not download offline model: $e')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _downloadingLocalStt = false;
          _localSttProgress = null;
        });
      }
    }
  }

  Future<void> _triggerManualSync() async {
    final engine = StateService.instance.syncEngine;
    if (engine == null) return;
    await engine.processQueue();
    if (!mounted) return;
    final stillPending = engine.pendingCount;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          engine.state == SyncState.unconfigured
              ? 'Cloud sync is not configured in this build. Nothing left this device.'
              : stillPending > 0
              ? '$stillPending changes are still queued.'
              : 'Sync finished with nothing left in the queue.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final listenables = <Listenable>[
      StateService.instance,
      InferenceService.instance,
      WorkspaceService.instance,
      AppPreferences.instance,
      if (StateService.instance.syncEngine != null)
        StateService.instance.syncEngine!,
    ];

    return ListenableBuilder(
      listenable: Listenable.merge(listenables),
      builder: (context, _) {
        final state = StateService.instance;
        final inference = InferenceService.instance;
        final workspace = WorkspaceService.instance;
        final syncEngine = state.syncEngine;

        final displayName = workspace.currentUserName.isNotEmpty
            ? workspace.currentUserName
            : (state.userName.isNotEmpty ? state.userName : 'Local profile');
        final displayEmail = workspace.currentUserEmail.isNotEmpty
            ? workspace.currentUserEmail
            : 'No account connected';
        final initial = displayName.trim().isEmpty
            ? 'M'
            : displayName.trim().substring(0, 1).toUpperCase();

        return Scaffold(
          backgroundColor: MarginColors.canvas,
          appBar: AppBar(
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_rounded),
              tooltip: 'Back',
              onPressed: () => Navigator.maybePop(context),
            ),
            title: Text('Settings', style: MarginTypography.headingSmall),
          ),
          body: SafeArea(
            top: false,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 44),
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        MarginCard(
                          child: Row(
                            children: [
                              Container(
                                width: 46,
                                height: 46,
                                alignment: Alignment.center,
                                decoration: const BoxDecoration(
                                  color: MarginColors.lavender,
                                  shape: BoxShape.circle,
                                ),
                                child: Text(
                                  initial,
                                  style: MarginTypography.headingSmall.copyWith(
                                    color: MarginColors.textOnAccent,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      displayName,
                                      style: MarginTypography.bodyMediumBold,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      displayEmail,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: MarginTypography.micro,
                                    ),
                                    const SizedBox(height: 7),
                                    const MarginScopePill(
                                      compact: true,
                                      showRole: true,
                                    ),
                                  ],
                                ),
                              ),
                              if (workspace.isAuthenticated)
                                TextButton(
                                  onPressed: () async {
                                    await workspace.signOut();
                                    if (!context.mounted) return;
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Signed out. Local encrypted data is still on this device.',
                                        ),
                                      ),
                                    );
                                  },
                                  child: const Text('Sign out'),
                                )
                              else if (widget.onSignIn != null)
                                FilledButton.tonal(
                                  onPressed: widget.onSignIn,
                                  child: const Text('Sign in'),
                                ),
                            ],
                          ),
                        ),
                        if (!FirebaseRuntimeConfig.isFirebaseReady) ...[
                          const SizedBox(height: 12),
                          const MarginNotice(
                            message: 'Accounts and cloud sync are not configured in this build. MARGIN is fully usable offline; your data stays encrypted on this device.',
                            tone: MarginNoticeTone.info,
                          ),
                        ],
                        const SizedBox(height: 26),
                        const MarginSectionHeader(title: 'Workspace'),
                        MarginCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              MarginFactRow(
                                label: 'Active workspace',
                                value:
                                    workspace.activeWorkspace?.name ??
                                    'Personal',
                              ),
                              MarginFactRow(
                                label: 'Your role',
                                value: workspace.currentRole.name,
                              ),
                              MarginFactRow(
                                label: 'Visibility',
                                value:
                                    workspace.activeWorkspace?.isPersonal ??
                                        true
                                    ? 'Only you, on this device'
                                    : 'Shared with workspace members',
                              ),
                              const SizedBox(height: 8),
                              Text(
                                workspace.currentRole.canEdit
                                    ? 'You can create and edit items here.'
                                    : 'Your role is read-only. Creating and editing are disabled.',
                                style: MarginTypography.micro,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 26),
                        const MarginSectionHeader(title: 'Capture'),
                        MarginCard(
                          child: Column(
                            children: [
                              ListTile(
                                leading: const Icon(Icons.touch_app_outlined),
                                contentPadding: EdgeInsets.zero,
                                title: Text(
                                  'Tap to start recording',
                                  style: MarginTypography.bodySmall.copyWith(
                                    color: MarginColors.textPrimary,
                                  ),
                                ),
                                subtitle: Text(
                                  'Tap once to begin, then tap finish. Easier with limited hand mobility.',
                                  style: MarginTypography.micro,
                                ),
                              ),
                              ListTile(
                                leading: const Icon(Icons.back_hand_outlined),
                                contentPadding: EdgeInsets.zero,
                                title: Text(
                                  'Hold to record',
                                  style: MarginTypography.bodySmall.copyWith(
                                    color: MarginColors.textPrimary,
                                  ),
                                ),
                                subtitle: Text(
                                  'Not available yet. Tap to record is available above.',
                                  style: MarginTypography.micro,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 26),
                        const MarginSectionHeader(title: 'AI & privacy'),
                        MarginCard(
                          child: Column(
                            children: [
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: Icon(
                                  inference.localSupported
                                      ? Icons.memory_rounded
                                      : Icons.cloud_outlined,
                                  size: 19,
                                  color: MarginColors.lavender,
                                ),
                                title: Text(
                                  'Current AI availability',
                                  style: MarginTypography.bodySmall.copyWith(
                                    color: MarginColors.textPrimary,
                                  ),
                                ),
                                subtitle: Text(
                                  inference.getConnectionStateLabel(),
                                  style: MarginTypography.micro,
                                ),
                              ),
                              const Divider(height: 1),
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: Icon(
                                  (_localSttCap?.isAvailable ?? false)
                                      ? Icons.verified_outlined
                                      : Icons.mic_none_rounded,
                                  size: 19,
                                  color: (_localSttCap?.isAvailable ?? false)
                                      ? MarginColors.mint
                                      : MarginColors.lavender,
                                ),
                                title: Text(
                                  'On-device speech-to-text',
                                  style: MarginTypography.bodySmall.copyWith(
                                    color: MarginColors.textPrimary,
                                  ),
                                ),
                                subtitle: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _downloadingLocalStt
                                          ? (_localSttProgress?.percent != null
                                              ? 'Downloading Whisper Tiny English (${_localSttProgress!.percent!.toStringAsFixed(0)}%)...'
                                              : (_localSttProgress?.detail ??
                                                  'Preparing offline Whisper model...'))
                                          : (_localSttCap == null
                                              ? 'Checking browser/device speech support...'
                                              : _localSttCap!.isAvailable
                                                  ? 'Whisper Tiny English installed for offline use (${_localSttCap!.hasWebGpu ? 'WebGPU' : 'WebAssembly'}).'
                                                  : _localSttCap!.reason),
                                      style: MarginTypography.micro,
                                    ),
                                    if (_downloadingLocalStt) ...[
                                      const SizedBox(height: 6),
                                      LinearProgressIndicator(
                                        minHeight: 3,
                                        value: _localSttProgress?.percent != null
                                            ? (_localSttProgress!.percent! / 100.0)
                                                .clamp(0.0, 1.0)
                                            : null,
                                      ),
                                    ],
                                    if (!_downloadingLocalStt &&
                                        (_localSttCap?.supported ?? false) &&
                                        !(_localSttCap?.isCached ?? false)) ...[
                                      const SizedBox(height: 8),
                                      OutlinedButton.icon(
                                        onPressed: _downloadLocalStt,
                                        icon: const Icon(
                                          Icons.download_outlined,
                                          size: 16,
                                        ),
                                        label: const Text(
                                          'Download offline model (~75 MB)',
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const Divider(height: 1),
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: Icon(
                                  (_localLlmCap?.isCached ?? false)
                                      ? Icons.verified_outlined
                                      : Icons.memory_rounded,
                                  size: 19,
                                  color: (_localLlmCap?.isCached ?? false)
                                      ? MarginColors.mint
                                      : MarginColors.lavender,
                                ),
                                title: Text(
                                  'On-device thought analysis',
                                  style: MarginTypography.bodySmall.copyWith(
                                    color: MarginColors.textPrimary,
                                  ),
                                ),
                                subtitle: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _downloadingLocalLlm
                                          ? (_localLlmProgress?.percent != null
                                              ? 'Downloading SmolLM2-360M (${_localLlmProgress!.percent!.toStringAsFixed(0)}%)...'
                                              : (_localLlmProgress?.detail ??
                                                  'Preparing local AI model...'))
                                          : (_localLlmCap == null
                                              ? 'Checking local AI model...'
                                              : _localLlmCap!.reason),
                                      style: MarginTypography.micro,
                                    ),
                                    if (_downloadingLocalLlm) ...[
                                      const SizedBox(height: 6),
                                      LinearProgressIndicator(
                                        minHeight: 3,
                                        value: _localLlmProgress?.percent != null
                                            ? (_localLlmProgress!.percent! / 100.0)
                                                .clamp(0.0, 1.0)
                                            : null,
                                      ),
                                    ],
                                    if (!_downloadingLocalLlm &&
                                        (_localLlmCap?.supported ?? false) &&
                                        !(_localLlmCap?.isCached ?? false)) ...[
                                      const SizedBox(height: 8),
                                      OutlinedButton.icon(
                                        onPressed: _downloadLocalLlm,
                                        icon: const Icon(
                                          Icons.download_outlined,
                                          size: 16,
                                        ),
                                        label: const Text(
                                          'Download local AI (~220 MB)',
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const Divider(height: 1),
                              SwitchListTile.adaptive(
                                contentPadding: EdgeInsets.zero,
                                title: Text(
                                  'Prefer on-device AI',
                                  style: MarginTypography.bodySmall.copyWith(
                                    color: MarginColors.textPrimary,
                                  ),
                                ),
                                subtitle: Text(
                                  inference.localSupported
                                      ? 'Use the on-device model when it is available.'
                                      : 'No supported on-device model was detected here.',
                                  style: MarginTypography.micro,
                                ),
                                value: inference.preferLocal,
                                onChanged: inference.setPreferLocal,
                              ),
                              const Divider(height: 1),
                              SwitchListTile.adaptive(
                                contentPadding: EdgeInsets.zero,
                                title: Text(
                                  'Allow cloud AI',
                                  style: MarginTypography.bodySmall.copyWith(
                                    color: MarginColors.textPrimary,
                                  ),
                                ),
                                subtitle: Text(
                                  'Lets MARGIN send a thought or recording to Firebase AI Logic for analysis or transcription. It is never sent anywhere else. Off by default.',
                                  style: MarginTypography.micro,
                                ),
                                value: inference.hasCloudConsent,
                                onChanged: (value) {
                                  inference.setCloudConsent(value);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        value
                                            ? 'Cloud AI allowed. Only what you choose to analyse is sent.'
                                            : 'Cloud AI turned off. Everything stays on this device.',
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 26),
                        const MarginSectionHeader(title: 'Storage & sync'),
                        MarginCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.lock_outline_rounded,
                                    size: 16,
                                    color: MarginColors.mint,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Encrypted local storage is active',
                                      style: MarginTypography.bodySmall
                                          .copyWith(
                                            color: MarginColors.textPrimary,
                                            fontWeight: FontWeight.w500,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              if (syncEngine == null)
                                Text(
                                  'Sync is not available in this build.',
                                  style: MarginTypography.micro,
                                )
                              else ...[
                                MarginFactRow(
                                  label: 'Cloud sync',
                                  value: FirebaseRuntimeConfig.isFirebaseReady
                                      ? _syncLabel(syncEngine.state)
                                      : 'Not configured — local only',
                                ),
                                MarginFactRow(
                                  label: 'Queued changes',
                                  value: '${syncEngine.pendingCount}',
                                ),
                                if (syncEngine.conflictCount > 0)
                                  MarginFactRow(
                                    label: 'Sync conflicts',
                                    value: '${syncEngine.conflictCount}',
                                  ),
                                if (syncEngine.lastError != null) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    syncEngine.lastError!,
                                    style: MarginTypography.micro.copyWith(
                                      color: MarginColors.peach,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    OutlinedButton.icon(
                                      onPressed:
                                          syncEngine.state == SyncState.syncing
                                          ? null
                                          : _triggerManualSync,
                                      icon: const Icon(
                                        Icons.sync_rounded,
                                        size: 17,
                                      ),
                                      label: Text(
                                        syncEngine.state == SyncState.syncing
                                            ? 'Syncing…'
                                            : 'Try syncing now',
                                      ),
                                    ),
                                    if (syncEngine.conflictCount > 0)
                                      OutlinedButton.icon(
                                        onPressed: () => _showConflictsSheet(
                                          context,
                                          state,
                                          syncEngine,
                                        ),
                                        icon: const Icon(
                                          Icons.warning_amber_rounded,
                                          size: 17,
                                          color: MarginColors.peach,
                                        ),
                                        label: const Text('Review conflicts'),
                                      ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 26),
                        const MarginSectionHeader(title: 'Appearance & motion'),
                        MarginCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'MARGIN uses a light, warm editorial workspace designed for comfortable long-form reading and writing. It follows your system text size and reduces motion automatically when your device asks for it.',
                                style: MarginTypography.bodySmall,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                MediaQuery.maybeDisableAnimationsOf(context) ??
                                        false
                                    ? 'Reduced motion is on.'
                                    : 'Reduced motion is off.',
                                style: MarginTypography.micro,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 26),
                        InkWell(
                          onTap: widget.onShowCelebration,
                          borderRadius: BorderRadius.circular(12),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.celebration_outlined,
                                  size: 18,
                                  color: MarginColors.textMuted,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'Preview the completion screen',
                                    style: MarginTypography.bodySmall,
                                  ),
                                ),
                                const Icon(
                                  Icons.arrow_forward_rounded,
                                  size: 16,
                                  color: MarginColors.textMuted,
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          'Database records are encrypted on this device; audio recordings are stored in app or browser storage. Deleting the app or clearing site data removes local data that has not been synced.',
                          style: MarginTypography.micro,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showConflictsSheet(
    BuildContext context,
    StateService state,
    SyncEngine engine,
  ) async {
    final unresolved = await state.syncQueueRepository.getUnresolvedOperations();
    if (!context.mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: MarginColors.surface,
      isScrollControlled: true,
      builder: (ctx) {
        var items = List<SyncOperation>.from(unresolved);
        return StatefulBuilder(
          builder: (ctx, setSheetState) => SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Sync conflicts & unresolved items',
                    style: MarginTypography.headingSmall,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Remote data was newer than your local change. Choose whether to retry your local version or keep the remote version.',
                    style: MarginTypography.bodySmall,
                  ),
                  const SizedBox(height: 14),
                  if (items.isEmpty)
                    Text('All conflicts resolved.', style: MarginTypography.bodyMedium)
                  else
                    ...items.map(
                      (op) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: MarginCard(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${op.entityType.toUpperCase()} • ${op.entityId}',
                                style: MarginTypography.bodyMediumBold,
                              ),
                              if (op.lastError != null) ...[
                                const SizedBox(height: 4),
                                Text(op.lastError!, style: MarginTypography.micro),
                              ],
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  TextButton(
                                    onPressed: () async {
                                      await state.syncQueueRepository
                                          .markCompleted(op.id);
                                      await engine.refreshPendingCount();
                                      setSheetState(
                                        () => items.removeWhere((e) => e.id == op.id),
                                      );
                                    },
                                    child: const Text('Keep remote'),
                                  ),
                                  const SizedBox(width: 8),
                                  FilledButton(
                                    onPressed: () async {
                                      op.status = 'pending';
                                      op.retryCount = 0;
                                      op.nextRetryAt = null;
                                      await state.syncQueueRepository
                                          .enqueueOperation(op);
                                      await engine.refreshPendingCount();
                                      setSheetState(
                                        () => items.removeWhere((e) => e.id == op.id),
                                      );
                                    },
                                    child: const Text('Retry local'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  String _syncLabel(SyncState state) {
    switch (state) {
      case SyncState.idle:
        return 'Up to date';
      case SyncState.syncing:
        return 'Syncing…';
      case SyncState.offline:
        return 'Offline — changes queued';
      case SyncState.unauthenticated:
        return 'Sign in to sync';
      case SyncState.unconfigured:
        return 'Not configured — local only';
      case SyncState.error:
        return 'Retry scheduled';
    }
  }
}
