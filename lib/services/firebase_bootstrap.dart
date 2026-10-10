import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'backend_config.dart';
import 'notification_service.dart';

class FirebaseBootstrap {
  static Future<void> initialize() async {
    if (!BackendConfig.enabled) return;
    await Firebase.initializeApp(
      options: FirebaseOptions(
        apiKey: BackendConfig.firebaseApiKey,
        appId: BackendConfig.firebaseAppId,
        messagingSenderId: BackendConfig.firebaseMessagingSenderId,
        projectId: BackendConfig.firebaseProjectId,
        storageBucket: BackendConfig.firebaseStorageBucket,
        androidClientId: BackendConfig.firebaseAndroidClientId.isEmpty ? null : BackendConfig.firebaseAndroidClientId,
        iosClientId: BackendConfig.firebaseIosClientId.isEmpty ? null : BackendConfig.firebaseIosClientId,
      ),
    );
    if (BackendConfig.appCheckEnabled) {
      await FirebaseAppCheck.instance.activate(
        providerAndroid: const AndroidPlayIntegrityProvider(),
        providerApple: const AppleAppAttestProvider(),
      );
    }
    await VitarinNotificationService.initialize();
  }
}
