import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';

/// `flutter run --dart-define=USE_EMULATORS=true` points the app at the local
/// Firebase Emulator Suite (ports from firebase.json) instead of the live
/// project. Seed it with `python3 scripts/seed_emulator.py`. Every Firebase
/// app needs this for itself: the app's own at start-up, the preview's before
/// its first use.
Future<void> connectToEmulators(FirebaseApp app) async {
  const host = 'localhost';
  await FirebaseAuth.instanceFor(app: app).useAuthEmulator(host, 9099);
  FirebaseFirestore.instanceFor(app: app).useFirestoreEmulator(host, 8080);
  FirebaseFunctions.instanceFor(app: app).useFunctionsEmulator(host, 5001);
  await FirebaseStorage.instanceFor(app: app).useStorageEmulator(host, 9199);
  debugPrint('Connected ${app.name} to Firebase emulators on $host');
}
