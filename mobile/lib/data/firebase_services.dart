import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../domain/event.dart';
import '../firebase_options.dart';
import 'local_store.dart';

class FirebaseEnvironment {
  const FirebaseEnvironment({required this.ready, this.error});
  final bool ready;
  final String? error;
  static Future<FirebaseEnvironment> initialize() async {
    if (!const bool.fromEnvironment(
      'FIREBASE_ENABLED',
      defaultValue: !bool.fromEnvironment('DEMO_MODE'),
    )) {
      return const FirebaseEnvironment(ready: false);
    }
    try {
      await Firebase.initializeApp(
        options: EventlyFirebaseOptions.currentPlatform,
      ).timeout(const Duration(seconds: 15));
      return const FirebaseEnvironment(ready: true);
    } catch (_) {
      return const FirebaseEnvironment(
        ready: false,
        error: 'Firebase не настроен. Каталог доступен без входа.',
      );
    }
  }
}

class FirebaseAccountRepository {
  FirebaseAccountRepository(this.auth, this.firestore, this.google);
  final FirebaseAuth auth;
  final FirebaseFirestore firestore;
  final GoogleSignIn google;

  Future<void> email(
    String email,
    String password, {
    bool register = false,
  }) async {
    final credential = register
        ? await auth.createUserWithEmailAndPassword(
            email: email.trim(),
            password: password,
          )
        : await auth.signInWithEmailAndPassword(
            email: email.trim(),
            password: password,
          );
    await _profile(credential.user!);
  }

  Future<void> signInGoogle() async {
    UserCredential credential;
    if (kIsWeb) {
      credential = await auth.signInWithPopup(GoogleAuthProvider());
    } else {
      final account = await google.signIn();
      if (account == null) return;
      final tokens = await account.authentication;
      credential = await auth.signInWithCredential(
        GoogleAuthProvider.credential(
          idToken: tokens.idToken,
          accessToken: tokens.accessToken,
        ),
      );
    }
    await _profile(credential.user!);
  }

  Future<void> _profile(User user) async {
    // Profile writes are queued by Firestore offline persistence.
    unawaited(
      firestore
          .collection('users')
          .doc(user.uid)
          .set({
            'email': user.email,
            'name': user.displayName ?? '',
            'updatedAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true))
          .catchError((Object _) {}),
    );
  }

  Future<void> signOut() async {
    // Remove this device's token from this account before changing identity.
    try {
      final token = await FirebaseMessaging.instance.getToken().timeout(
        const Duration(seconds: 5),
      );
      final uid = auth.currentUser?.uid;
      if (token != null && uid != null) {
        await firestore
            .collection('users')
            .doc(uid)
            .collection('devices')
            .doc(token)
            .delete()
            .timeout(const Duration(seconds: 5));
      }
    } catch (_) {
      /* Logging out remains possible when push is unavailable. */
    }
    await auth.signOut();
    if (!kIsWeb) {
      try {
        await google.signOut().timeout(const Duration(seconds: 5));
      } catch (_) {
        /* Firebase session is already closed. */
      }
    }
  }
}

class StoredFavoriteRepository implements FavoriteRepository {
  StoredFavoriteRepository(this.store, this.scope, {this.firestore});
  final LocalStore store;
  final String scope;
  final FirebaseFirestore? firestore;

  @override
  Future<Set<int>> load() => store.favoriteIds(scope);

  Future<Set<int>> sync() async {
    final cloud = firestore;
    if (cloud == null) return load();
    final revision = store.favoriteRevision(scope);
    final pending = await store.pendingFavorites(scope);
    for (final change in pending.entries) {
      await _send(
        change.key,
        change.value.selected,
      ).timeout(const Duration(seconds: 8));
      await store.acknowledgeFavorite(scope, change.key, change.value.revision);
    }
    final snapshot = await cloud
        .collection('users')
        .doc(scope)
        .collection('favorites')
        .get()
        .timeout(const Duration(seconds: 8));
    final remote = snapshot.docs
        .map((e) => int.tryParse(e.id))
        .whereType<int>()
        .toSet();
    await store.replaceRemoteFavorites(scope, remote, revision);
    return load();
  }

  @override
  Future<void> set(int id, bool selected) async {
    await store.setFavorite(
      scope,
      id,
      selected,
      pendingSync: firestore != null,
    );
    final cloud = firestore;
    if (cloud == null) return;
    final change = (await store.pendingFavorites(scope))[id]!;
    // SQLite keeps an outbox until the exact edit is acknowledged. A rejected
    // cloud write must not silently discard a local favorite on the next sync.
    unawaited(
      _send(id, selected)
          .timeout(const Duration(seconds: 8))
          .then((_) => store.acknowledgeFavorite(scope, id, change.revision))
          .catchError((Object _) {}),
    );
  }

  Future<void> _send(int id, bool selected) {
    final doc = firestore!
        .collection('users')
        .doc(scope)
        .collection('favorites')
        .doc('$id');
    return selected
        ? doc.set({'eventId': id, 'updatedAt': FieldValue.serverTimestamp()})
        : doc.delete();
  }
}

class PushService {
  PushService(this.messaging, this.firestore);
  final FirebaseMessaging messaging;
  final FirebaseFirestore firestore;
  StreamSubscription<String>? _refresh;

  Future<bool> enable(String uid) async {
    final permission = await messaging.requestPermission();
    if (permission.authorizationStatus != AuthorizationStatus.authorized &&
        permission.authorizationStatus != AuthorizationStatus.provisional) {
      return false;
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      // An iOS permission alone does not mean APNs registration succeeded.
      final apnsToken = await messaging.getAPNSToken().timeout(
        const Duration(seconds: 10),
      );
      if (apnsToken == null) {
        throw const AppFailure(
          'Уведомления пока недоступны на этом устройстве. Попробуйте позже.',
        );
      }
    }
    Future<void> save(String token) => firestore
        .collection('users')
        .doc(uid)
        .collection('devices')
        .doc(token)
        .set({'token': token, 'updatedAt': FieldValue.serverTimestamp()});
    final token = await messaging
        .getToken(
          vapidKey: kIsWeb
              ? const String.fromEnvironment('FCM_VAPID_KEY')
              : null,
        )
        .timeout(const Duration(seconds: 10));
    if (token == null) return false;
    await save(token).timeout(const Duration(seconds: 8));
    await _refresh?.cancel();
    _refresh = messaging.onTokenRefresh.listen((token) {
      unawaited(save(token).catchError((Object _) {}));
    });
    return true;
  }

  void dispose() {
    unawaited(_refresh?.cancel());
  }
}
