import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import '../../firebase_options.dart';

/// Build-time and runtime configuration for Firebase & Firebase AI Logic.
/// No API keys or credentials are committed in source control.
class FirebaseRuntimeConfig {
  static const String aiModel = String.fromEnvironment(
    'FIREBASE_AI_MODEL',
    defaultValue: 'gemini-3.8-flash',
  );

  static const bool useVertexAI = bool.fromEnvironment(
    'FIREBASE_USE_VERTEX_AI',
    defaultValue: false,
  );

  static const bool enableCloudSync = bool.fromEnvironment(
    'ENABLE_FIREBASE_SYNC',
    defaultValue: true,
  );

  static bool _firebaseInitialized = false;
  static String? _initError;

  static bool get isFirebaseReady =>
      _firebaseInitialized && Firebase.apps.isNotEmpty;
  static String? get initError => _initError;

  static Future<void> initializeIfConfigured() async {
    if (_firebaseInitialized) return;
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform,
        );
      }
      _firebaseInitialized = true;
      _initError = null;
    } catch (e) {
      _firebaseInitialized = false;
      _initError =
          'Cloud AI and Workspace Sync are not configured for this build. On-device features work locally; run `flutterfire configure` to enable Firebase.';
      debugPrint('[FirebaseRuntimeConfig] Not configured: $e');
    }
  }
}
