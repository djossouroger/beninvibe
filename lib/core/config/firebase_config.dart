import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

class FirebaseConfig {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) return web;
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      default:
        return web;
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyBWdKh16yHdUq8BH2GmM0SwMJXHfUADZsM',
    authDomain: 'beninvibe-52020.firebaseapp.com',
    projectId: 'beninvibe-52020',
    storageBucket: 'beninvibe-52020.firebasestorage.app',
    messagingSenderId: '411495296064',
    appId: '1:411495296064:web:86d7cb4b183a4f8e9703a5',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyBWdKh16yHdUq8BH2GmM0SwMJXHfUADZsM',
    projectId: 'beninvibe-52020',
    storageBucket: 'beninvibe-52020.firebasestorage.app',
    messagingSenderId: '411495296064',
    appId: '1:411495296064:android:REMPLACER_APRES_AJOUT_APP_ANDROID',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyBWdKh16yHdUq8BH2GmM0SwMJXHfUADZsM',
    projectId: 'beninvibe-52020',
    storageBucket: 'beninvibe-52020.firebasestorage.app',
    messagingSenderId: '411495296064',
    appId: '1:411495296064:ios:REMPLACER_APRES_AJOUT_APP_IOS',
    iosBundleId: 'com.beninvibe.app',
  );
}