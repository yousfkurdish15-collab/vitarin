class BackendConfig {
  // Firebase is enabled for the connected Vitarin project.
  static const enabled = bool.fromEnvironment('VITARIN_BACKEND_ENABLED', defaultValue: true);
  static const appCheckEnabled = bool.fromEnvironment('VITARIN_APP_CHECK_ENABLED', defaultValue: false);

  // These values come from the registered Vitarin Android Firebase app.
  // They are client configuration values; server secrets are never stored here.
  static const firebaseApiKey = String.fromEnvironment('VITARIN_FIREBASE_API_KEY', defaultValue: 'AIzaSyCPYmY95vF8AaD9Cyrl2EAkHUQO0QJBGqk');
  static const firebaseAppId = String.fromEnvironment('VITARIN_FIREBASE_APP_ID', defaultValue: '1:354170677354:android:45bb7e2e2f7bd82e774213');
  static const firebaseMessagingSenderId = String.fromEnvironment('VITARIN_FIREBASE_MESSAGING_SENDER_ID', defaultValue: '354170677354');
  static const firebaseProjectId = String.fromEnvironment('VITARIN_FIREBASE_PROJECT_ID', defaultValue: 'vitarin');
  static const firebaseStorageBucket = String.fromEnvironment('VITARIN_FIREBASE_STORAGE_BUCKET', defaultValue: 'vitarin.firebasestorage.app');
  static const firebaseAndroidClientId = String.fromEnvironment('VITARIN_FIREBASE_ANDROID_CLIENT_ID');
  static const firebaseIosClientId = String.fromEnvironment('VITARIN_FIREBASE_IOS_CLIENT_ID');
  static const googleWebClientId = String.fromEnvironment('VITARIN_GOOGLE_WEB_CLIENT_ID');
  static const mapsApiKey = String.fromEnvironment('VITARIN_MAPS_API_KEY');
}
