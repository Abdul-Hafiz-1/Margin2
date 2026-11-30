import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

class LocalLlmCapability {
  final bool supported;
  final String modelId;
  final int estimatedSizeMb;
  final bool isCached;
  final bool hasWebGpu;
  final String reason;

  const LocalLlmCapability({
    required this.supported,
    this.modelId = 'HuggingFaceTB/SmolLM2-360M-Instruct',
    this.estimatedSizeMb = 220,
    this.isCached = false,
    this.hasWebGpu = false,
    required this.reason,
  });
}

class LocalLlmProgress {
  final String stage;
  final int loadedBytes;
  final int totalBytes;
  final double? percent;
  final String? detail;

  const LocalLlmProgress({
    required this.stage,
    this.loadedBytes = 0,
    this.totalBytes = 0,
    this.percent,
    this.detail,
  });
}

@JS('marginLocalLlm')
external JSObject? get _marginLocalLlm;

@JS('document')
external JSObject? get _document;

class LocalLlmBridge {
  static Future<JSObject?> _ensureLoaded() async {
    if (_marginLocalLlm != null) return _marginLocalLlm;
    final doc = _document;
    if (doc == null) return null;
    try {
      final head = doc.getProperty<JSObject?>('head'.toJS);
      if (head == null) return _marginLocalLlm;
      final completer = Completer<void>();
      final script = doc.callMethod<JSObject>('createElement'.toJS, 'script'.toJS);
      script.setProperty('src'.toJS, 'margin_local_llm.js'.toJS);
      script.setProperty('onload'.toJS, ((JSAny? _) {
        if (!completer.isCompleted) completer.complete();
      }).toJS);
      script.setProperty('onerror'.toJS, ((JSAny? _) {
        if (!completer.isCompleted) completer.complete();
      }).toJS);
      head.callMethod<JSAny?>('appendChild'.toJS, script);
      await completer.future.timeout(const Duration(seconds: 5), onTimeout: () {});
    } catch (_) {}
    return _marginLocalLlm;
  }

  static Future<LocalLlmCapability> checkCapability() async {
    final bridge = await _ensureLoaded();
    if (bridge == null) {
      return const LocalLlmCapability(
        supported: false,
        reason: 'Local AI script (margin_local_llm.js) is not loaded.',
      );
    }
    try {
      final promise = bridge.callMethod<JSPromise<JSString>>('checkCapability'.toJS);
      final map = jsonDecode((await promise.toDart).toDart) as Map<String, dynamic>;
      return LocalLlmCapability(
        supported: map['supported'] == true,
        modelId: map['modelId'] as String? ?? 'HuggingFaceTB/SmolLM2-135M-Instruct',
        estimatedSizeMb: (map['estimatedSizeMb'] as num?)?.toInt() ?? 95,
        isCached: map['isCached'] == true,
        hasWebGpu: map['hasWebGpu'] == true,
        reason: map['reason'] as String? ?? '',
      );
    } catch (e) {
      return LocalLlmCapability(
        supported: false,
        reason: 'Could not check local AI capability: $e',
      );
    }
  }

  static Future<void> prepareModel({
    void Function(LocalLlmProgress progress)? onProgress,
  }) async {
    final bridge = await _ensureLoaded();
    if (bridge == null) throw StateError('Local AI runtime is not loaded.');
    final cb = ((JSString s) {
      onProgress?.call(_parseProgress(s.toDart));
    }).toJS;
    await bridge.callMethod<JSPromise<JSString>>('prepareModel'.toJS, cb).toDart;
  }

  static Future<String> analyzeThought({
    required String title,
    required String content,
    required bool isBlueprint,
    void Function(LocalLlmProgress progress)? onProgress,
  }) async {
    final bridge = await _ensureLoaded();
    if (bridge == null) throw StateError('Local AI runtime is not loaded.');
    final cb = ((JSString s) {
      onProgress?.call(_parseProgress(s.toDart));
    }).toJS;
    final promise = bridge.callMethod<JSPromise<JSString>>(
      'analyzeThought'.toJS,
      title.toJS,
      content.toJS,
      isBlueprint.toJS,
      cb,
    );
    return (await promise.toDart).toDart;
  }

  static Future<String> answerFollowUp({
    required String title,
    required String content,
    required String question,
  }) async {
    final bridge = await _ensureLoaded();
    if (bridge == null) throw StateError('Local AI runtime is not loaded.');
    final promise = bridge.callMethod<JSPromise<JSString>>(
      'answerFollowUp'.toJS,
      title.toJS,
      content.toJS,
      question.toJS,
    );
    return (await promise.toDart).toDart;
  }

  static void cancel() {
    _marginLocalLlm?.callMethod<JSAny?>('cancel'.toJS);
  }

  static LocalLlmProgress _parseProgress(String raw) {
    final map = jsonDecode(raw) as Map<String, dynamic>;
    return LocalLlmProgress(
      stage: map['stage'] as String? ?? 'loading',
      loadedBytes: (map['loaded'] as num?)?.toInt() ?? 0,
      totalBytes: (map['total'] as num?)?.toInt() ?? 0,
      percent: (map['progress'] as num?)?.toDouble(),
      detail: map['detail'] as String?,
    );
  }
}
