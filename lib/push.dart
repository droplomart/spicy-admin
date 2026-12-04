import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import 'api.dart';

/// google-services.json থেকে নেওয়া মান (Spicy Admin)
const FirebaseOptions _options = FirebaseOptions(
  apiKey: 'AIzaSyBAkTB04xP4_wTr2mbLQZNdg_WeD2ebJDo',
  appId: '1:538118928316:android:3f3edcbc7fa8814805ddb9',
  messagingSenderId: '538118928316',
  projectId: 'spicy-chicken-b3d47',
  storageBucket: 'spicy-chicken-b3d47.firebasestorage.app',
);

class Push {
  static bool _ready = false;

  /// অ্যাপ চালুর সময় একবার
  static Future<void> init() async {
    try {
      await Firebase.initializeApp(options: _options);
      _ready = true;
    } catch (_) {
      _ready = false;
    }
  }

  /// লগইনের পর: এই ফোনের ঠিকানা সার্ভারে পাঠাও
  static Future<void> register() async {
    if (!_ready) return;
    try {
      final fm = FirebaseMessaging.instance;
      await fm.requestPermission(alert: true, sound: true, badge: true);
      final token = await fm.getToken();
      if (token != null) await Api.post('fcm.php', {'action': 'save', 'token': token});
      fm.onTokenRefresh.listen((t) {
        Api.post('fcm.php', {'action': 'save', 'token': t}).catchError((_) => null);
      });
    } catch (_) {}
  }

  /// লগআউটের আগে: এই ফোনে আর নোটিফিকেশন যাবে না
  static Future<void> unregister() async {
    if (!_ready) return;
    try {
      await Api.post('fcm.php', {'action': 'remove'});
      await FirebaseMessaging.instance.deleteToken();
    } catch (_) {}
  }
}
