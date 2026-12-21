import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../firebase_options.dart';

class FirebaseBoot {
  static bool available = false;

  static Future<void> init() async {
    try {
      final FirebaseOptions? options = DefaultFirebaseOptions.currentPlatform;
      // ignore: unnecessary_null_comparison
      if (options == null) return;
      await Firebase.initializeApp(options: options);
      if (FirebaseAuth.instance.currentUser == null) {
        await FirebaseAuth.instance.signInAnonymously();
      }
      available = true;
    } catch (e) {
      debugPrint('Firebase no disponible: $e');
    }
  }

  static String? get uid => available ? FirebaseAuth.instance.currentUser?.uid : null;
}
