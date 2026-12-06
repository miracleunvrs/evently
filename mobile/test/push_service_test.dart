import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:evently_mobile/data/firebase_services.dart';
import 'package:evently_mobile/domain/event.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

class PermissionResult extends Fake implements NotificationSettings {
  PermissionResult(this.authorizationStatus);
  @override
  final AuthorizationStatus authorizationStatus;
}

class MessagingWithoutApns extends Fake implements FirebaseMessaging {
  MessagingWithoutApns(this.permission);
  final AuthorizationStatus permission;
  int apnsReads = 0;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #requestPermission) {
      return Future<NotificationSettings>.value(PermissionResult(permission));
    }
    return super.noSuchMethod(invocation);
  }

  @override
  Future<String?> getAPNSToken() async {
    apnsReads++;
    return null;
  }
}

// Any accidental Firestore call fails, so permission/APNs failures cannot save
// a device token or report a successful subscription.
class UnusedFirestore extends Fake implements FirebaseFirestore {}

void main() {
  setUp(() => debugDefaultTargetPlatformOverride = TargetPlatform.iOS);
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test('denied notification permission does not register a token', () async {
    final messaging = MessagingWithoutApns(AuthorizationStatus.denied);
    final service = PushService(messaging, UnusedFirestore());
    expect(await service.enable('test-user'), isFalse);
    expect(messaging.apnsReads, 0);
    service.dispose();
  });

  test(
    'iOS permission without APNs reports unavailability before FCM',
    () async {
      final messaging = MessagingWithoutApns(AuthorizationStatus.authorized);
      final service = PushService(messaging, UnusedFirestore());
      await expectLater(
        service.enable('test-user'),
        throwsA(isA<AppFailure>()),
      );
      expect(messaging.apnsReads, 1);
      service.dispose();
    },
  );
}
