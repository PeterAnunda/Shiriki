/// App-wide settings. None of these are secret.
class AppConfig {
  AppConfig._();

  static const firebaseProjectId = 'shiriki-app-c28a7';

  /// Domain Firebase uses for email sign-in links that open the Android app.
  static const authLinkDomain = 'shiriki-app-c28a7.firebaseapp.com';
  static const androidPackage = 'social.shiriki.shiriki';

  static const cloudinaryCloud = 'emik9dsy';

  /// An unsigned upload preset limited to images in the Shiriki folder.
  static const cloudinaryPreset = 'shiriki_items';

  /// The "Web client ID" from Firebase Authentication's Google provider.
  /// Google sign-in on Android stays hidden until this is set.
  static const googleWebClientId = '297368053337-q0o53dmnud6j7m8pugt36pg4c6g34qr9.apps.googleusercontent.com';
}
