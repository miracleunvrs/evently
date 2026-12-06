// Public Firebase client identifiers copied from the Evently console.
// These identify the app; authorization is enforced by Firebase Auth and Rules.
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

abstract final class EventlyFirebaseOptions {
  static const projectId = 'evently-87130';
  static const senderId = '943776170816';
  static const apiKey = 'AIzaSyAwnZgW-TpwoCBf-iQf--lMHMf3rNGKkFI';
  static const androidApiKey = 'AIzaSyB0u0XDANl01aY9iYORtKmmYjudyYtmwLk';
  static const iosApiKey = 'AIzaSyBWrfzeKGE7Y6UtlzW8UbDMXLWgmaZym7k';
  static const googleWebClientId =
      '943776170816-37tsrlsprn2ed55ui11erl9a88rpep3j.apps.googleusercontent.com';
  static const googleIosClientId =
      '943776170816-tpf3i773vtbfki6v90be6i9cpl3ke1vq.apps.googleusercontent.com';
  static const webAppId = '1:943776170816:web:4ac8bfde5dfe55133af0a5';
  static const androidAppId = '1:943776170816:android:cb1a06be94aa9e523af0a5';
  static const iosAppId = '1:943776170816:ios:e41617d427dbc96c3af0a5';

  static FirebaseOptions get currentPlatform {
    final appId = kIsWeb
        ? webAppId
        : switch (defaultTargetPlatform) {
            TargetPlatform.android => androidAppId,
            TargetPlatform.iOS => iosAppId,
            _ => throw UnsupportedError(
              'Firebase is configured for Android, iOS and web.',
            ),
          };
    const overrideApp = String.fromEnvironment('FIREBASE_APP_ID');
    return FirebaseOptions(
      apiKey: const String.fromEnvironment('FIREBASE_API_KEY').isNotEmpty
          ? const String.fromEnvironment('FIREBASE_API_KEY')
          : kIsWeb
          ? apiKey
          : defaultTargetPlatform == TargetPlatform.iOS
          ? iosApiKey
          : androidApiKey,
      appId: overrideApp.isEmpty ? appId : overrideApp,
      messagingSenderId: const String.fromEnvironment(
        'FIREBASE_SENDER_ID',
        defaultValue: senderId,
      ),
      projectId: const String.fromEnvironment(
        'FIREBASE_PROJECT_ID',
        defaultValue: projectId,
      ),
      authDomain: const String.fromEnvironment(
        'FIREBASE_AUTH_DOMAIN',
        defaultValue: 'evently-87130.firebaseapp.com',
      ),
      storageBucket: 'evently-87130.firebasestorage.app',
      iosBundleId: 'kz.evently.eventlyMobile',
    );
  }
}
