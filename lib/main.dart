import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'app/app.dart';
import 'core/config/firebase_runtime_config.dart';
import 'core/services/inference_service.dart';
import 'core/services/state_service.dart';
import 'core/services/workspace_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
    ),
  );

  await FirebaseRuntimeConfig.initializeIfConfigured();
  WorkspaceService.instance.initialize();
  await StateService.instance.initialize();
  await InferenceService.instance.refreshCapabilities();

  runApp(const MarginApp());
}
