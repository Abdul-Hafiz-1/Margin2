import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../../core/models/models.dart';
import '../../core/services/attachment_service.dart';
import '../../core/services/audio_capture_service.dart';
import '../../core/services/state_service.dart';
import '../../core/services/workspace_service.dart';
import '../../shared/components/margin_ui.dart';
import '../../shared/components/voice_recorder.dart';
import '../../theme/colors.dart';
import '../../theme/typography.dart';

class ThoughtCaptureScreen extends StatefulWidget {
  final JournalEntry? initialEntry;
  final bool startInVoiceMode;
  final ValueChanged<JournalEntry> onSaved;
  final ValueChanged<JournalEntry> onAnalyzeImmediately;

  const ThoughtCaptureScreen({
    super.key,
    this.initialEntry,
    this.startInVoiceMode = false,
    required this.onSaved,
    required this.onAnalyzeImmediately,
  });

  @override
  State<ThoughtCaptureScreen> createState() => _ThoughtCaptureScreenState();
}

class _ThoughtCaptureScreenState extends State<ThoughtCaptureScreen> {
  static const _uuid = Uuid();
  final AttachmentService _attachmentService = AttachmentService();
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _contentController = TextEditingController();

  late final String _entryId;
  String? _selectedProjectId;
  String? _destinationWorkspaceId;

  bool _isVoice = false;
  String? _audioFilePath;
  int _audioDurationSeconds = 0;
  String? _originalTranscription;
  List<Attachment> _attachments = [];

  bool _isSaving = false;
  String? _errorMessage;
  late String _initialTitle;
  late String _initialContent;

  @override
  void initState() {
    super.initState();
    final entry = widget.initialEntry;
    _entryId = entry?.id ?? 'j_${_uuid.v4()}';
    _titleController.text = entry?.title ?? '';
    _contentController.text = entry?.content ?? '';
    _selectedProjectId = entry?.linkedProjectId;
    _destinationWorkspaceId =
        entry?.workspaceId ??
        WorkspaceService.instance.workspaces
            .where((w) => w.isPersonal)
            .firstOrNull
            ?.id;
    _isVoice = entry?.isVoice ?? false;
    _audioFilePath = entry?.audioFilePath;
    _audioDurationSeconds = entry?.audioDurationSeconds ?? 0;
    _originalTranscription = entry?.originalTranscription;
    _attachments = List<Attachment>.from(entry?.attachments ?? []);
    _initialTitle = _titleController.text;
    _initialContent = _contentController.text;

    _titleController.addListener(_onFieldChanged);
    _contentController.addListener(_onFieldChanged);

    if (widget.startInVoiceMode) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openVoiceRecorder();
      });
    }
  }

  @override
  void dispose() {
    _titleController.removeListener(_onFieldChanged);
    _contentController.removeListener(_onFieldChanged);
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  void _onFieldChanged() => setState(() {});

  bool get _isDirty {
    if (_titleController.text != _initialTitle) return true;
    if (_contentController.text != _initialContent) return true;
    if (_audioFilePath != widget.initialEntry?.audioFilePath) return true;
    if (_selectedProjectId != widget.initialEntry?.linkedProjectId) return true;
    final initialDestination =
        widget.initialEntry?.workspaceId ??
        WorkspaceService.instance.workspaces
            .where((w) => w.isPersonal)
            .firstOrNull
            ?.id;
    if (_destinationWorkspaceId != initialDestination) return true;
    final original = widget.initialEntry?.attachments ?? const <Attachment>[];
    if (original.length != _attachments.length) return true;
    for (var i = 0; i < original.length; i++) {
      if (original[i].id != _attachments[i].id) return true;
    }
    return false;
  }

  Future<void> _openVoiceRecorder() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: Colors.transparent,
      builder: (ctx) => VoiceRecorderWidget(
        onFinished: (capture) {
          Navigator.pop(ctx);
          _applyVoiceCapture(capture);
        },
        onCancelled: () => Navigator.pop(ctx),
      ),
    );
  }

  void _applyVoiceCapture(VoiceCaptureResult capture) {
    setState(() {
      _isVoice = true;
      _audioFilePath = capture.audioFilePath;
      _audioDurationSeconds = capture.durationSeconds;
      _originalTranscription = capture.transcript;
      if (capture.transcript.isNotEmpty) {
        final existing = _contentController.text.trim();
        _contentController.text = existing.isEmpty
            ? capture.transcript
            : '$existing\n\n${capture.transcript}';
        if (_titleController.text.trim().isEmpty) {
          _titleController.text = _deriveTitle(capture.transcript);
        }
      }
    });
  }

  Future<void> _pickAttachments() async {
    try {
      final picked = await _attachmentService.pickAttachments(
        journalEntryId: _entryId,
      );
      if (picked.isNotEmpty && mounted) {
        setState(() => _attachments.addAll(picked));
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = 'Could not attach that file. $e');
    }
  }

  String _deriveTitle(String text) {
    final firstLine = text
        .split('\n')
        .firstWhere((l) => l.trim().isNotEmpty, orElse: () => '')
        .trim();
    if (firstLine.isEmpty) return 'Voice note';
    final sentence = firstLine.split('.').first.trim();
    return sentence.length <= 60 ? sentence : '${sentence.substring(0, 57)}…';
  }

  Future<void> _handleSave({required bool reviewWithAi}) async {
    final text = _contentController.text.trim();
    final hasAudio = _audioFilePath != null;

    if (text.isEmpty && !hasAudio) {
      setState(() {
        _errorMessage =
            'Write or record something first. Nothing has been saved yet.';
      });
      return;
    }
    if (reviewWithAi && text.isEmpty) {
      setState(() {
        _errorMessage = 'Add a transcript before reviewing with AI. You can save the audio without one.';
      });
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    final title = _titleController.text.trim().isNotEmpty
        ? _titleController.text.trim()
        : _deriveTitle(text);

    final selectedProject = StateService.instance.projects
        .where((p) => p.id == _selectedProjectId)
        .firstOrNull;

    final now = DateTime.now();
    final immutableOriginal = widget.initialEntry?.originalCapturedText ?? text;
    final destination = _destinationWorkspaceId;

    final entry = JournalEntry(
      id: _entryId,
      title: title,
      content: text,
      originalCapturedText: immutableOriginal,
      originalTranscription:
          _originalTranscription ?? widget.initialEntry?.originalTranscription,
      createdAt: widget.initialEntry?.createdAt ?? now,
      updatedAt: now,
      version: widget.initialEntry?.version ?? 1,
      tags: [
        'Thought',
        if (_isVoice) 'VoiceNote',
        if (selectedProject != null) selectedProject.category,
      ],
      linkedProjectId: _selectedProjectId,
      linkedProjectName: selectedProject?.name,
      linkedProjectIds:
          widget.initialEntry?.linkedProjectIds ??
          (_selectedProjectId != null ? [_selectedProjectId!] : []),
      latestAnalysisId: widget.initialEntry?.latestAnalysisId,
      analysisRevisions: widget.initialEntry?.analysisRevisions ?? [],
      isVoice: _isVoice,
      audioFilePath: _audioFilePath,
      audioDurationSeconds: _audioDurationSeconds,
      attachments: _attachments,
      isAnalyzed: widget.initialEntry?.isAnalyzed ?? false,
      insight: widget.initialEntry?.insight,
      workspaceId: destination,
      authorId: WorkspaceService.instance.currentUserId,
    );

    try {
      if (widget.initialEntry == null) {
        await StateService.instance.addJournalEntry(entry);
      } else {
        await StateService.instance.updateJournalEntry(entry);
      }
      if (!mounted) return;
      _initialTitle = _titleController.text;
      _initialContent = _contentController.text;
      if (reviewWithAi) {
        widget.onAnalyzeImmediately(entry);
      } else {
        widget.onSaved(entry);
      }
    } on PermissionDeniedException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _errorMessage = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _errorMessage =
            'This thought could not be written to encrypted storage. $e';
      });
    }
  }

  Future<void> _confirmDiscard() async {
    final discard = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Discard this thought?'),
        content: const Text(
          'Your unsaved writing will be lost. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep writing'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: MarginColors.error),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (discard == true && mounted) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final projects = StateService.instance.projects;
    final editing = widget.initialEntry != null;
    final originalText = widget.initialEntry?.originalCapturedText;
    final showOriginal =
        originalText != null &&
        originalText.trim().isNotEmpty &&
        originalText.trim() != _contentController.text.trim();

    return PopScope(
      canPop: !_isDirty || _isSaving,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _confirmDiscard();
      },
      child: Scaffold(
        backgroundColor: MarginColors.canvas,
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            tooltip: 'Back',
            onPressed: () {
              if (_isDirty && !_isSaving) {
                _confirmDiscard();
              } else {
                Navigator.maybePop(context);
              }
            },
          ),
          title: Text(
            editing ? 'Edit thought' : 'New thought',
            style: MarginTypography.headingSmall,
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: _isSaving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text('Saved on this device', style: MarginTypography.micro),
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 720),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (_errorMessage != null) ...[
                            MarginNotice(
                              message: _errorMessage!,
                              tone: MarginNoticeTone.error,
                              dismissible: true,
                              onDismiss: () =>
                                  setState(() => _errorMessage = null),
                            ),
                            const SizedBox(height: 14),
                          ],
                          _DestinationSelector(
                            destinationId: _destinationWorkspaceId,
                            onChanged: (id) =>
                                setState(() => _destinationWorkspaceId = id),
                          ),
                          const SizedBox(height: 18),
                          TextField(
                            controller: _titleController,
                            textInputAction: TextInputAction.next,
                            style: MarginTypography.displaySmall.copyWith(
                              fontSize: 24,
                            ),
                            decoration: InputDecoration(
                              hintText: 'Add a title (optional)',
                              hintStyle: MarginTypography.displaySmall.copyWith(
                                fontSize: 24,
                                color: MarginColors.textFaint,
                              ),
                              filled: false,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              contentPadding: EdgeInsets.zero,
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _contentController,
                            autofocus: !widget.startInVoiceMode,
                            minLines: 10,
                            maxLines: null,
                            keyboardType: TextInputType.multiline,
                            style: MarginTypography.journal,
                            decoration: InputDecoration(
                              hintText: 'Start anywhere. No title, project or category required.',
                              hintStyle: MarginTypography.journal.copyWith(
                                color: MarginColors.textFaint,
                              ),
                              filled: false,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              contentPadding: EdgeInsets.zero,
                            ),
                          ),
                          const SizedBox(height: 18),
                          if (_attachments.isNotEmpty) ...[
                            const MarginSectionHeader(title: 'Attachments'),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: _attachments
                                  .map(
                                    (att) => InputChip(
                                      avatar: const Icon(
                                        Icons.attach_file_rounded,
                                        size: 15,
                                      ),
                                      label: ConstrainedBox(
                                        constraints: const BoxConstraints(
                                          maxWidth: 180,
                                        ),
                                        child: Text(
                                          att.fileName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      onDeleted: () => setState(
                                        () => _attachments.removeWhere(
                                          (a) => a.id == att.id,
                                        ),
                                      ),
                                      deleteButtonTooltipMessage:
                                          'Remove ${att.fileName}',
                                    ),
                                  )
                                  .toList(),
                            ),
                            const SizedBox(height: 18),
                          ],
                          if (_isVoice && _audioFilePath != null)
                            MarginCard(
                              color: MarginColors.surfaceInset,
                              padding: const EdgeInsets.all(13),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.graphic_eq_rounded,
                                    size: 18,
                                    color: MarginColors.lavender,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Voice recording · ${_formatDuration(_audioDurationSeconds)}',
                                          style: MarginTypography.bodySmall
                                              .copyWith(
                                                color: MarginColors.textPrimary,
                                              ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          'Audio is stored in this app\'s documents folder. Playback is not available in this build.',
                                          style: MarginTypography.micro,
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    onPressed: () => setState(() {
                                      _isVoice = false;
                                      _audioFilePath = null;
                                      _audioDurationSeconds = 0;
                                    }),
                                    tooltip: 'Detach recording',
                                    icon: const Icon(
                                      Icons.close_rounded,
                                      size: 17,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          if (showOriginal) ...[
                            const SizedBox(height: 16),
                            _OriginalTextPanel(text: originalText),
                          ],
                          if (projects.isNotEmpty) ...[
                            const SizedBox(height: 20),
                            Row(
                              children: [
                                const Icon(
                                  Icons.folder_outlined,
                                  size: 15,
                                  color: MarginColors.textMuted,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Project',
                                  style: MarginTypography.caption,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: DropdownButtonHideUnderline(
                                    child: DropdownButton<String?>(
                                      value:
                                          projects.any(
                                            (p) => p.id == _selectedProjectId,
                                          )
                                          ? _selectedProjectId
                                          : null,
                                      isExpanded: true,
                                      dropdownColor: MarginColors.surfaceHigh,
                                      hint: Text(
                                        'None',
                                        style: MarginTypography.bodySmall,
                                      ),
                                      items: [
                                        DropdownMenuItem<String?>(
                                          value: null,
                                          child: Text(
                                            'None',
                                            style: MarginTypography.bodySmall,
                                          ),
                                        ),
                                        ...projects.map(
                                          (p) => DropdownMenuItem<String?>(
                                            value: p.id,
                                            child: Text(
                                              p.name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: MarginTypography.bodySmall,
                                            ),
                                          ),
                                        ),
                                      ],
                                      onChanged: (value) => setState(
                                        () => _selectedProjectId = value,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              _CaptureActions(
                isSaving: _isSaving,
                onAttach: _pickAttachments,
                onRecord: _openVoiceRecorder,
                onSave: () => _handleSave(reviewWithAi: false),
                onSaveAndReview: () => _handleSave(reviewWithAi: true),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatDuration(int seconds) {
    final m = seconds ~/ 60;
    final s = seconds % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }
}

class _DestinationSelector extends StatelessWidget {
  final String? destinationId;
  final ValueChanged<String?> onChanged;

  const _DestinationSelector({
    required this.destinationId,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: WorkspaceService.instance,
      builder: (context, _) {
        final service = WorkspaceService.instance;
        final workspaces = service.workspaces;
        final shared = workspaces.where((w) => !w.isPersonal).toList();
        final current =
            workspaces.where((w) => w.id == destinationId).firstOrNull ??
            service.activeWorkspace;

        if (shared.isEmpty) {
          return Row(
            children: [
              const Icon(
                Icons.lock_outline_rounded,
                size: 14,
                color: MarginColors.mint,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  'Personal workspace · thought text is stored on this device.',
                  style: MarginTypography.micro.copyWith(
                    color: MarginColors.textMuted,
                  ),
                ),
              ),
            ],
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Save to', style: MarginTypography.micro),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final workspace in workspaces)
                  ChoiceChip(
                    label: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          workspace.isPersonal
                              ? Icons.lock_outline_rounded
                              : Icons.group_outlined,
                          size: 13,
                          color: workspace.isPersonal
                              ? MarginColors.mint
                              : MarginColors.sky,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          workspace.isPersonal ? 'Personal' : workspace.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                    selected: current?.id == workspace.id,
                    onSelected: (_) => onChanged(workspace.id),
                  ),
              ],
            ),
            if (current != null && !current.isPersonal) ...[
              const SizedBox(height: 8),
              Text(
                'Intended for ${current.name}. Sharing requires a working connection and workspace permissions.',
                style: MarginTypography.micro.copyWith(color: MarginColors.sky),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _CaptureActions extends StatelessWidget {
  final bool isSaving;
  final VoidCallback onAttach;
  final VoidCallback onRecord;
  final VoidCallback onSave;
  final VoidCallback onSaveAndReview;

  const _CaptureActions({
    required this.isSaving,
    required this.onAttach,
    required this.onRecord,
    required this.onSave,
    required this.onSaveAndReview,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      decoration: const BoxDecoration(
        color: MarginColors.canvasRaised,
        border: Border(top: BorderSide(color: MarginColors.borderSubtle)),
      ),
      child: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Row(
              children: [
                IconButton(
                  onPressed: isSaving ? null : onRecord,
                  tooltip: 'Record a voice note',
                  icon: const Icon(Icons.mic_none_rounded),
                ),
                IconButton(
                  onPressed: isSaving ? null : onAttach,
                  tooltip: 'Attach a file',
                  icon: const Icon(Icons.attach_file_rounded),
                ),
                const Spacer(),
                OutlinedButton(
                  onPressed: isSaving ? null : onSave,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                  ),
                  child: const Text('Save'),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: isSaving ? null : onSaveAndReview,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                  icon: const Icon(Icons.auto_awesome_rounded, size: 16),
                  label: Text(isSaving ? 'Saving…' : 'Save & review'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OriginalTextPanel extends StatelessWidget {
  final String text;

  const _OriginalTextPanel({required this.text});

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: 8),
        title: Text(
          'Original captured text',
          style: MarginTypography.caption.copyWith(
            color: MarginColors.textSecondary,
          ),
        ),
        iconColor: MarginColors.textMuted,
        collapsedIconColor: MarginColors.textMuted,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: MarginColors.surfaceInset,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: MarginColors.borderSubtle),
              ),
              child: SelectableText(
                text,
                style: MarginTypography.bodySmall.copyWith(height: 1.6),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
