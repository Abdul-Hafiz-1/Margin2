import 'package:flutter/foundation.dart';

import 'storage_service.dart';

enum CaptureInteractionMode { tap, hold }

extension CaptureInteractionModeLabel on CaptureInteractionMode {
  String get label => this == CaptureInteractionMode.hold ? 'Hold to speak' : 'Tap to start';
  String get description => this == CaptureInteractionMode.hold
      ? 'Press and hold the microphone to record. Release to finish. A tap alternative is always available.'
      : 'Tap once to start recording and tap again to finish.';
}

/// Small, persistent product preferences. Kept separate from domain state so
/// preferences can be read during launch before the workspace hydrates.
class AppPreferences extends ChangeNotifier {
  static final AppPreferences instance = AppPreferences._internal();
  AppPreferences._internal();

  static const _onboardingKey = 'onboarding_complete';
  static const _captureModeKey = 'capture_interaction_mode';
  static const _showTipsKey = 'show_contextual_tips';

  CaptureInteractionMode _captureMode = CaptureInteractionMode.tap;
  bool _onboardingComplete = false;
  bool _showContextualTips = true;
  bool _initialized = false;

  CaptureInteractionMode get captureMode => _captureMode;
  bool get onboardingComplete => _onboardingComplete;
  bool get showContextualTips => _showContextualTips;
  bool get isInitialized => _initialized;

  void initialize() {
    if (_initialized || !StorageService.instance.isInitialized) return;
    final box = StorageService.instance.settingsBox;
    _onboardingComplete = box.get(_onboardingKey, defaultValue: false) == true;
    _captureMode = box.get(_captureModeKey, defaultValue: 'tap') == 'hold'
        ? CaptureInteractionMode.hold
        : CaptureInteractionMode.tap;
    _showContextualTips = box.get(_showTipsKey, defaultValue: true) == true;
    _initialized = true;
  }

  Future<void> setOnboardingComplete(bool value) async {
    _onboardingComplete = value;
    if (StorageService.instance.isInitialized) {
      await StorageService.instance.settingsBox.put(_onboardingKey, value);
    }
    notifyListeners();
  }

  Future<void> setCaptureMode(CaptureInteractionMode mode) async {
    _captureMode = mode;
    if (StorageService.instance.isInitialized) {
      await StorageService.instance.settingsBox.put(_captureModeKey, mode.name);
    }
    notifyListeners();
  }

  Future<void> setShowContextualTips(bool value) async {
    _showContextualTips = value;
    if (StorageService.instance.isInitialized) {
      await StorageService.instance.settingsBox.put(_showTipsKey, value);
    }
    notifyListeners();
  }
}
