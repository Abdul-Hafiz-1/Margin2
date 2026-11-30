import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

class LocalSttCapability {
  final bool supported;
  final String modelId;
  final int estimatedSizeMb;
  final bool isCached;
  final bool hasWebGpu;
  final String reason;

  const LocalSttCapability({
    required this.supported,
    this.modelId = 'onnx-community/whisper-tiny.en',
    this.estimatedSizeMb = 75,
    this.isCached = false,
    this.hasWebGpu = false,
    required this.reason,
  });
}

class LocalSttProgress {
  final String stage;
  final String? file;
  final int loadedBytes;
  final int totalBytes;
  final double? percent;
  final String? detail;

  const LocalSttProgress({
    required this.stage,
    this.file,
    this.loadedBytes = 0,
    this.totalBytes = 0,
    this.percent,
    this.detail,
  });
}

class LocalSttOutput {
  final String text;
  final String device;

  const LocalSttOutput({required this.text, required this.device});
}

@JS('marginLocalStt')
external JSObject? get _marginLocalStt;

@JS('document')
external JSObject? get _document;

class LocalSttBridge {
  static Future<JSObject?> _ensureBridgeLoaded() async {
    if (_marginLocalStt != null) return _marginLocalStt;
    final doc = _document;
    if (doc == null) return null;
    try {
      final head = doc.getProperty<JSObject?>('head'.toJS);
      if (head == null) return _marginLocalStt;
      final completer = Completer<void>();
      final script = doc.callMethod<JSObject>(
        'createElement'.toJS,
        'script'.toJS,
      );
      script.setProperty('src'.toJS, 'margin_local_stt.js'.toJS);
      script.setProperty(
        'onload'.toJS,
        ((JSAny? _) {
          if (!completer.isCompleted) completer.complete();
        }).toJS,
      );
      script.setProperty(
        'onerror'.toJS,
        ((JSAny? _) {
          if (!completer.isCompleted) completer.complete();
        }).toJS,
      );
      head.callMethod<JSAny?>('appendChild'.toJS, script);
      await completer.future.timeout(
        const Duration(seconds: 5),
        onTimeout: () {},
      );
    } catch (_) {}
    return _marginLocalStt;
  }

  static Future<LocalSttCapability> checkCapability() async {
    final bridge = await _ensureBridgeLoaded();
    if (bridge == null) {
      return const LocalSttCapability(
        supported: false,
        reason:
            'Local speech runtime script (margin_local_stt.js) is not loaded. Hard-refresh the page (Ctrl+Shift+R) or restart `flutter run`.',
      );
    }
    try {
      final promise = bridge.callMethod<JSPromise<JSString>>('checkCapability'.toJS);
      final jsonStr = (await promise.toDart).toDart;
      final map = jsonDecode(jsonStr) as Map<String, dynamic>;
      return LocalSttCapability(
        supported: map['supported'] == true,
        modelId: map['modelId'] as String? ?? 'onnx-community/whisper-tiny.en',
        estimatedSizeMb: (map['estimatedSizeMb'] as num?)?.toInt() ?? 75,
        isCached: map['isCached'] == true,
        hasWebGpu: map['hasWebGpu'] == true,
        reason: map['reason'] as String? ?? '',
      );
    } catch (e) {
      return LocalSttCapability(
        supported: false,
        reason: 'Could not check browser speech capability: $e',
      );
    }
  }

  static Future<void> prepareModel({
    void Function(LocalSttProgress progress)? onProgress,
  }) async {
    final bridge = await _ensureBridgeLoaded();
    if (bridge == null) {
      throw StateError('Local speech runtime is not loaded.');
    }
    final jsCallback = ((JSString payload) {
      if (onProgress == null) return;
      onProgress(_parseProgress(payload.toDart));
    }).toJS;

    final promise = bridge.callMethod<JSPromise<JSString>>(
      'prepareModel'.toJS,
      jsCallback,
    );
    await promise.toDart;
  }

  static Future<LocalSttOutput> transcribeBlob(
    String filePath, {
    void Function(LocalSttProgress progress)? onProgress,
  }) async {
    final bridge = await _ensureBridgeLoaded();
    if (bridge == null) {
      throw StateError('Local speech runtime is not loaded.');
    }
    final jsCallback = ((JSString payload) {
      if (onProgress == null) return;
      onProgress(_parseProgress(payload.toDart));
    }).toJS;

    final promise = bridge.callMethod<JSPromise<JSString>>(
      'transcribeBlob'.toJS,
      filePath.toJS,
      jsCallback,
    );
    final jsonStr = (await promise.toDart).toDart;
    final map = jsonDecode(jsonStr) as Map<String, dynamic>;
    return LocalSttOutput(
      text: map['text'] as String? ?? '',
      device: map['device'] as String? ?? 'wasm',
    );
  }

  static void cancel() {
    _marginLocalStt?.callMethod<JSAny?>('cancel'.toJS);
  }

  static LocalSttProgress _parseProgress(String jsonStr) {
    final map = jsonDecode(jsonStr) as Map<String, dynamic>;
    return LocalSttProgress(
      stage: map['stage'] as String? ?? 'loading',
      file: map['file'] as String?,
      loadedBytes: (map['loaded'] as num?)?.toInt() ?? 0,
      totalBytes: (map['total'] as num?)?.toInt() ?? 0,
      percent: (map['progress'] as num?)?.toDouble(),
      detail: map['detail'] as String?,
    );
  }
}
