/// App-wide settings. None of these are secret.
class AppConfig {
  AppConfig._();

  static const firebaseProjectId = 'shiriki-app-c28a7';

  /// Domain Firebase uses for email sign-in links that open the Android app.
  static const authLinkDomain = 'shiriki-app-c28a7.firebaseapp.com';
  static const androidPackage = 'social.shiriki.shiriki';

  /// Public contact address shown in the terms and privacy policy.
  static const supportEmail = 'help.shiriki@gmail.com';

  /// Date shown at the top of the terms and privacy policy.
  static const legalUpdated = '25 November 2026';

  /// The notification worker's address, e.g. https://shiriki-notify.<account>.workers.dev.
  /// Notifications stay off until this is set.
  static const notifyUrl = 'https://shiriki-notify.help-shiriki.workers.dev';

  /// Firebase Cloud Messaging's public "Web Push certificate" key, for notifications on the web.
  static const webPushKey =
      'BHQyD75kb8xmoRKAqmQQJlnp7KNWO61h3HCZwlT1XTsinnloZpEb6qEYBUIwUI7dtun9LNZdgjMlW22rVcxwCzg';

  static const cloudinaryCloud = 'emlk9dsy';

  /// An unsigned upload preset limited to images in the Shiriki folder.
  static const cloudinaryPreset = 'shiriki_items';

  /// The "Web client ID" from Firebase Authentication's Google provider.
  /// Google sign-in on Android stays hidden until this is set.
  static const googleWebClientId = '297368053337-q0o53dmnud6j7m8pugt36pg4c6g34qr9.apps.googleusercontent.com';
}
