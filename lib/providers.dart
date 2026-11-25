import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'config.dart';
import 'core/booking.dart';
import 'data/account_repository.dart';
import 'data/auth_repository.dart';
import 'data/item_repository.dart';
import 'data/location_service.dart';
import 'data/photo_uploader.dart';
import 'data/profile_repository.dart';
import 'data/push_service.dart';
import 'data/request_repository.dart';
import 'data/safety_repository.dart';
import 'models/borrow_request.dart';
import 'models/item.dart';
import 'models/profile.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) => AuthRepository(FirebaseAuth.instance));

final profileRepositoryProvider =
    Provider<ProfileRepository>((ref) => ProfileRepository(FirebaseFirestore.instance));

final photoUploaderProvider = Provider<PhotoUploader>((ref) => PhotoUploader());

final itemRepositoryProvider = Provider<ItemRepository>(
    (ref) => ItemRepository(FirebaseFirestore.instance, ref.watch(photoUploaderProvider)));

final locationServiceProvider = Provider<LocationService>((ref) => LocationService());

final authStateProvider = StreamProvider<User?>((ref) => ref.watch(authRepositoryProvider).authStateChanges());

final myProfileProvider = StreamProvider<Profile?>((ref) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return Stream.value(null);
  return ref.watch(profileRepositoryProvider).watch(user.uid);
});

final myItemsProvider = StreamProvider<List<Item>>((ref) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return Stream.value(const []);
  return ref.watch(itemRepositoryProvider).watchOwnedBy(user.uid);
});

final itemProvider = StreamProvider.family<Item?, String>(
    (ref, id) => ref.watch(itemRepositoryProvider).watch(id));

/// Search radius chosen on the browse screen.
const radiusChoicesKm = [2.0, 5.0, 10.0, 25.0];

final nearbyItemsProvider = FutureProvider.family<List<NearbyItem>, double>((ref, radiusKm) async {
  final profile = ref.watch(myProfileProvider).value;
  if (profile == null) return const [];
  final blocked = ref.watch(blockedProvider).value ?? const <String>{};
  final items = await ref.watch(itemRepositoryProvider).nearby(
        lat: profile.lat,
        lng: profile.lng,
        radiusKm: radiusKm,
        excludeOwnerId: profile.uid,
      );
  return items.where((n) => !blocked.contains(n.item.ownerId)).toList();
});

// Requests

final notifyClientProvider = Provider<NotifyClient>((ref) => NotifyClient(FirebaseAuth.instance));

final pushServiceProvider = Provider<PushService>((ref) => PushService(FirebaseFirestore.instance));

final requestRepositoryProvider = Provider<RequestRepository>(
    (ref) => RequestRepository(FirebaseFirestore.instance, ref.watch(notifyClientProvider)));

final receivedRequestsProvider = StreamProvider<List<BorrowRequest>>((ref) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return Stream.value(const []);
  return ref.watch(requestRepositoryProvider).received(user.uid);
});

final sentRequestsProvider = StreamProvider<List<BorrowRequest>>((ref) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return Stream.value(const []);
  return ref.watch(requestRepositoryProvider).sent(user.uid);
});

final requestProvider = StreamProvider.family<BorrowRequest?, String>(
    (ref, id) => ref.watch(requestRepositoryProvider).watch(id));

final messagesProvider = StreamProvider.family<List<ChatMessage>, String>(
    (ref, id) => ref.watch(requestRepositoryProvider).messages(id));

final bookedRangesProvider = StreamProvider.family<List<DayRange>, String>(
    (ref, itemId) => ref.watch(requestRepositoryProvider).bookedRanges(itemId));

/// The signed-in person's open request for an item, if any.
final myOpenRequestProvider = StreamProvider.family<BorrowRequest?, String>((ref, itemId) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return Stream.value(null);
  return ref.watch(requestRepositoryProvider).openRequest(itemId: itemId, borrowerId: user.uid);
});

/// Requests waiting on the signed-in person: new ones to answer, plus unread messages.
final requestsBadgeProvider = Provider<int>((ref) {
  final uid = ref.watch(authStateProvider).value?.uid;
  if (uid == null) return 0;
  final all = [
    ...?ref.watch(receivedRequestsProvider).value,
    ...?ref.watch(sentRequestsProvider).value,
  ];
  return all.where((r) => r.needsActionFrom(uid) || r.hasUnreadFor(uid)).length;
});

// Safety

final safetyRepositoryProvider = Provider<SafetyRepository>((ref) => SafetyRepository(FirebaseFirestore.instance));

/// People the signed-in person has blocked.
final blockedProvider = StreamProvider<Set<String>>((ref) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return Stream.value(const <String>{});
  return ref.watch(safetyRepositoryProvider).blockedBy(user.uid);
});

final accountRepositoryProvider = Provider<AccountRepository>((ref) => AccountRepository(
      FirebaseAuth.instance,
      FirebaseFirestore.instance,
      ref.watch(requestRepositoryProvider),
    ));

/// Whether this device gets push notifications (rechecked after turning them on).
final pushEnabledProvider = FutureProvider<bool>((ref) async {
  if (AppConfig.notifyUrl.isEmpty || !PushService.supported) return true;
  return ref.watch(pushServiceProvider).isEnabled();
});
