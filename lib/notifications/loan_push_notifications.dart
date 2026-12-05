import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'loan_local_notifications.dart';

class LoanPushNotifications {
  LoanPushNotifications._();

  static final instance = LoanPushNotifications._();

  static const _apiKey = String.fromEnvironment('FIREBASE_ANDROID_API_KEY');
  static const _appId = String.fromEnvironment('FIREBASE_ANDROID_APP_ID');
  static const _senderId = String.fromEnvironment(
    'FIREBASE_MESSAGING_SENDER_ID',
  );
  static const _projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');

  static bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static bool get isConfigured =>
      _isAndroid &&
      _apiKey.isNotEmpty &&
      _appId.isNotEmpty &&
      _senderId.isNotEmpty &&
      _projectId.isNotEmpty;

  static Future<void> initializeFirebaseIfConfigured() async {
    if (!isConfigured || Firebase.apps.isNotEmpty) return;

    try {
      await Firebase.initializeApp(
        options: const FirebaseOptions(
          apiKey: _apiKey,
          appId: _appId,
          messagingSenderId: _senderId,
          projectId: _projectId,
        ),
      );
    } catch (error, stackTrace) {
      debugPrint(
        'Firebase untuk notifikasi belum dapat dimulai: $error\n$stackTrace',
      );
    }
  }

  FirebaseMessaging? _messaging;
  StreamSubscription<RemoteMessage>? _messageSubscription;
  StreamSubscription<String>? _tokenSubscription;
  Completer<String>? _registrationCompleter;
  String? _userId;
  String? _token;
  bool _enabled = false;

  bool get isReady => _messaging != null;

  bool isActiveForUser(String userId) =>
      _enabled && _userId == userId && _messaging != null;

  Future<bool> enableForUser(String userId) async {
    if (!isConfigured) return false;
    await initializeFirebaseIfConfigured();
    if (Firebase.apps.isEmpty) return false;

    _messaging ??= FirebaseMessaging.instance;
    _userId = userId;
    _listenForMessages();

    final permission = await _messaging!.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    final allowed =
        permission.authorizationStatus == AuthorizationStatus.authorized ||
        permission.authorizationStatus == AuthorizationStatus.provisional;
    if (!allowed) {
      _enabled = false;
      final currentToken = _token;
      if (currentToken != null) {
        await _saveToken(currentToken, userId, enabled: false);
      }
      return false;
    }

    _enabled = true;
    try {
      final installationId = await _registerAndGetInstallationId();
      _token = installationId;
      await _saveToken(installationId, userId, enabled: true);
      return true;
    } catch (error, stackTrace) {
      _enabled = false;
      debugPrint('Registrasi FCM gagal: $error\n$stackTrace');
      return false;
    }
  }

  Future<void> disableForUser(String userId) async {
    _userId = userId;
    _enabled = false;
    final token = _token;
    if (token != null) await _saveToken(token, userId, enabled: false);
  }

  Future<void> unregisterCurrentDevice() async {
    if (!isConfigured) return;
    final client = Supabase.instance.client;
    final userId = client.auth.currentUser?.id;
    if (userId == null) return;

    try {
      if (_messaging == null) {
        await initializeFirebaseIfConfigured();
        if (Firebase.apps.isNotEmpty) {
          _messaging = FirebaseMessaging.instance;
        }
      }
      final token = _token;
      if (token != null) {
        await client
            .from('push_device_tokens')
            .delete()
            .eq('user_id', userId)
            .eq('token', token);
      }
      await _messaging?.unregister();
    } catch (error, stackTrace) {
      debugPrint(
        'Token notifikasi perangkat gagal dilepas: $error\n$stackTrace',
      );
    } finally {
      _enabled = false;
      _userId = null;
      _token = null;
    }
  }

  void _listenForMessages() {
    _messageSubscription ??= FirebaseMessaging.onMessage.listen((message) {
      final notification = message.notification;
      if (!_enabled || notification == null) return;
      final messageId = message.messageId ?? DateTime.now().toIso8601String();
      unawaited(
        LoanLocalNotifications.instance
            .showRemoteMessage(
              id: messageId.hashCode & 0x3fffffff,
              title: notification.title ?? 'Pembaruan peminjaman',
              body: notification.body ?? 'Ada perubahan pada peminjaman Anda.',
              payload: message.data['loan_id'] == null
                  ? null
                  : 'loan:${message.data['loan_id']}',
            )
            .catchError((Object error, StackTrace stackTrace) {
              debugPrint(
                'Notifikasi push foreground gagal ditampilkan: $error',
              );
            }),
      );
    });

    _tokenSubscription ??= _messaging!.onRegistered.listen((token) {
      final userId = _userId;
      _token = token;
      final completer = _registrationCompleter;
      if (completer != null && !completer.isCompleted) {
        completer.complete(token);
      }
      if (userId == null) return;
      unawaited(
        _saveToken(token, userId, enabled: _enabled).catchError((
          Object error,
          StackTrace stackTrace,
        ) {
          debugPrint('Token push terbaru gagal disimpan: $error');
        }),
      );
    });
  }

  Future<String> _registerAndGetInstallationId() async {
    final completer = Completer<String>();
    _registrationCompleter = completer;
    await _messaging!.register();
    if (_token != null) return _token!;
    return completer.future.timeout(const Duration(seconds: 30));
  }

  Future<void> _saveToken(
    String token,
    String userId, {
    required bool enabled,
  }) async {
    await Supabase.instance.client.from('push_device_tokens').upsert({
      'token': token,
      'user_id': userId,
      'platform': 'android',
      'enabled': enabled,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }, onConflict: 'token');
  }
}
