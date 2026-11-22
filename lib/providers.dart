import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'data/auth_repository.dart';
import 'data/item_repository.dart';
import 'data/location_service.dart';
import 'data/photo_uploader.dart';
import 'data/profile_repository.dart';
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
  return ref.watch(itemRepositoryProvider).nearby(
        lat: profile.lat,
        lng: profile.lng,
        radiusKm: radiusKm,
        excludeOwnerId: profile.uid,
      );
});
