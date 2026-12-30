import 'dart:async';
import 'dart:convert';
import 'dart:developer' as dev;
import 'dart:io';
import 'dart:typed_data';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app/router.dart';
import '../../state/auth_controller.dart';
import '../../state/core_providers.dart';
import '../../state/data_providers.dart';

/// معالج إشعارات الخلفية التلقائي (عند إغلاق التطبيق أو وجوده في الخلفية)
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  if (Firebase.apps.isEmpty) {
    await Firebase.initializeApp();
  }
  dev.log('FCM Background message: ${message.messageId}');
}

/// خدمة إدارة وتلقي إشعارات Firebase Cloud Messaging (FCM) والتنبيهات الحية
class FcmService {
  FcmService(this._ref);

  final Ref _ref;
  FirebaseMessaging get _fcm => FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();

  static const AndroidNotificationChannel _channel = AndroidNotificationChannel(
    'masar_notifications',
    'إشعارات مسار',
    description: 'قناة إشعارات مسار الرسمية للتنبيهات الفورية والطلبات',
    importance: Importance.max,
    playSound: true,
    enableVibration: true,
  );

  bool _initialized = false;
  bool _listenersAttached = false;
  Future<void>? _initializing;
  RealtimeChannel? _realtimeChannel;
  StreamSubscription<RemoteMessage>? _onMessageSub;
  StreamSubscription<RemoteMessage>? _onOpenedSub;
  StreamSubscription<String>? _onRegisteredSub;
  String? _pendingTapPayload;
  final Map<String, DateTime> _recentShownKeys = {};

  bool _shouldSkipDuplicate({
    String? notificationId,
    required String type,
    required String title,
    required String body,
  }) {
    final now = DateTime.now();
    _recentShownKeys.removeWhere(
      (_, ts) => now.difference(ts) > const Duration(seconds: 10),
    );
    final cleanId = notificationId?.trim() ?? '';
    final idKey = cleanId.isNotEmpty ? 'id:$cleanId' : null;
    final sigKey = 'sig:$type|${title.trim()}|${body.trim()}';

    final alreadyShown =
        (idKey != null && _recentShownKeys.containsKey(idKey)) ||
        _recentShownKeys.containsKey(sigKey);

    if (idKey != null) _recentShownKeys[idKey] = now;
    _recentShownKeys[sigKey] = now;
    return alreadyShown;
  }

  /// تنظيف الاشتراكات وقناة التحديث اللحظي عند إغلاق المزود.
  void dispose() {
    _onMessageSub?.cancel();
    _onMessageSub = null;
    _onOpenedSub?.cancel();
    _onOpenedSub = null;
    _onRegisteredSub?.cancel();
    _onRegisteredSub = null;
    _listenersAttached = false;
    _removeRealtimeChannel();
  }

  void _removeRealtimeChannel() {
    if (_realtimeChannel == null) return;
    try {
      _ref.read(supabaseClientProvider).removeChannel(_realtimeChannel!);
    } catch (_) {}
    _realtimeChannel = null;
  }

  /// تنظيف رمز الجهاز والمواضيع وقناة التحديث اللحظي عند تسجيل الخروج لمنع تسرب إشعارات الحساب السابق.
  Future<void> cleanupOnSignOut({bool clearRemoteToken = true}) async {
    _pendingTapPayload = null;
    _recentShownKeys.clear();
    _removeRealtimeChannel();

    if (clearRemoteToken) {
      try {
        await _ref.read(authRepositoryProvider).saveFcmToken('');
      } catch (_) {}
    }

    try {
      await Future.wait([
        _fcm.unsubscribeFromTopic('admins'),
        _fcm.unsubscribeFromTopic('distributors'),
        _fcm.unsubscribeFromTopic('customers'),
      ]);
    } catch (_) {}
  }

  /// تنفيذ التنقل المؤجل لإشعار فتح التطبيق من حالة الإغلاق بعد اكتمال المصادقة وشاشة البداية.
  void flushPendingNavigation() {
    final pending = _pendingTapPayload;
    if (pending == null) return;
    if (_ref.read(currentProfileProvider) == null) return;
    _pendingTapPayload = null;
    _onNotificationTapped(pending);
  }

  /// تهيئة إشعارات فايربيس وقنوات أندرويد وربطها بالتنبيهات.
  /// تُمنع التشغيلات المتوازية وتُسمح بإعادة المحاولة بعد الفشل.
  Future<void> initialize() {
    if (_initialized) return Future<void>.value();
    return _initializing ??= _initialize();
  }

  Future<void> _initialize() async {
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }

      // طلب الصلاحيات
      final settings = await _fcm.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        provisional: false,
      );
      dev.log('FCM Permission status: ${settings.authorizationStatus}');

      // تهيئة الإشعارات المنبثقة المحلية للواجهة الأمامية
      const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
      const initSettings = InitializationSettings(android: androidInit);
      await _local.initialize(
        settings: initSettings,
        onDidReceiveNotificationResponse: (response) {
          _onNotificationTapped(response.payload);
        },
      );

      // إنشاء القناة على أندرويد وطلب إذن إشعارات أندرويد 13 فما فوق
      final androidImplementation = _local
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await androidImplementation?.createNotificationChannel(_channel);
      await androidImplementation?.requestNotificationsPermission();

      // إعدادات العرض في الواجهة الأمامية
      await _fcm.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

      _attachListeners();

      // الاشتراك بالموضوع العام لجميع المستخدمين
      await _fcm.subscribeToTopic('all_users');
      await _fcm.register();
      await syncToken();

      // التعامل مع فتح التطبيق من إشعار وهو مغلق تماماً (تأجيل حتى اكتمال المصادقة)
      final initialMessage = await _fcm.getInitialMessage();
      if (initialMessage != null) {
        final payload = jsonEncode(initialMessage.data);
        if (_ref.read(currentProfileProvider) != null &&
            _ref.read(splashAnimationDoneProvider)) {
          _onNotificationTapped(payload);
        } else {
          _pendingTapPayload = payload;
        }
      }

      _initialized = true;
    } catch (e) {
      dev.log('FCM Initialization error: $e');
      rethrow;
    } finally {
      _initializing = null;
    }
  }

  void _attachListeners() {
    if (_listenersAttached) return;

    // استقبال إشعارات فايربيس والتطبيق في الواجهة الأمامية.
    _onMessageSub = FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      if (_ref.read(currentProfileProvider) == null) return;
      final notification = message.notification;
      final android = message.notification?.android;

      if (notification != null && !kIsWeb) {
        final title = notification.title ?? 'تنبيه جديد';
        final body = notification.body ?? '';
        final type = (message.data['type']?.toString()) ?? 'info';
        final notifIdStr = message.data['notification_id']?.toString();

        if (!_shouldSkipDuplicate(
          notificationId: notifIdStr,
          type: type,
          title: title,
          body: body,
        )) {
          final imgUrl =
              android?.imageUrl ??
              (message.data['image_url']?.toString().trim());
          final localId = int.tryParse(notifIdStr ?? '') ?? notification.hashCode;
          showLocalNotification(
            id: localId,
            title: title,
            body: body,
            payload: jsonEncode(message.data),
            icon: android?.smallIcon,
            imageUrl: (imgUrl?.isEmpty ?? true) ? null : imgUrl,
          );
        }

        _ref.invalidate(notificationsProvider);
        _ref.invalidate(unreadNotificationsProvider);
        if (type == 'chat') {
          _ref.invalidate(chatConversationsProvider);
          _ref.invalidate(unreadChatCountProvider);
        } else if (type == 'invoice_tracking') {
          _ref.invalidate(invoiceRequestsProvider);
          _ref.invalidate(trackingEventsProvider);
        }
      }
    });

    // النقر على الإشعار من شريط التنبيهات.
    _onOpenedSub = FirebaseMessaging.onMessageOpenedApp.listen((
      RemoteMessage message,
    ) {
      dev.log('FCM Message clicked: ${message.data}');
      final payload = jsonEncode(message.data);
      if (_ref.read(currentProfileProvider) != null) {
        _onNotificationTapped(payload);
      } else {
        _pendingTapPayload = payload;
      }
    });

    // الاستماع لتحديث رمز الجهاز وحفظه.
    _onRegisteredSub = _fcm.onRegistered.listen((newToken) {
      if (_ref.read(currentProfileProvider) == null) return;
      dev.log('FCM onRegistered Token: $newToken');
      _ref.read(authRepositoryProvider).saveFcmToken(newToken);
    });

    _listenersAttached = true;
  }

  /// الاستماع لجدول التنبيهات في قاعدة البيانات وعرض أي تنبيه جديد كإشعار نظام.
  /// يُعاد استدعاؤها بأمان عند تسجيل الدخول أو تبديل الحساب لربط القناة بجلسة معتمدة.
  void listenToDatabaseAlerts() {
    try {
      final client = _ref.read(supabaseClientProvider);

      // تنظيف القناة السابقة إن وُجدت لمنع ازدواجية الاستماع أو البقاء بجلسة مجهولة
      if (_realtimeChannel != null) {
        client.removeChannel(_realtimeChannel!);
        _realtimeChannel = null;
      }

      final channelName =
          'public:notifications_${DateTime.now().millisecondsSinceEpoch}';
      _realtimeChannel = client
          .channel(channelName)
          .onPostgresChanges(
            event: PostgresChangeEvent.insert,
            schema: 'public',
            table: 'notifications',
            callback: (payload) {
              final record = payload.newRecord;
              dev.log('New database alert received: $record');

              final profile = _ref.read(currentProfileProvider);
              if (profile == null) return;
              final targetRole = (record['target_role'] as String?) ?? 'all';
              final recipientId = record['recipient_id'] as String?;

              bool shouldNotify = false;
              if (recipientId != null) {
                shouldNotify = recipientId == profile.id;
              } else if (targetRole == 'all') {
                shouldNotify = true;
              } else if (targetRole == 'admin' && profile.isAdmin) {
                shouldNotify = true;
              } else if (targetRole == 'distributor' && profile.isDistributor) {
                shouldNotify = true;
              } else if (targetRole == 'customer' && profile.isCustomer) {
                shouldNotify = true;
              }

              if (shouldNotify) {
                final id =
                    (record['id'] as num?)?.toInt() ??
                    DateTime.now().millisecondsSinceEpoch;
                final title = (record['title'] as String?) ?? 'تنبيه جديد';
                final body = (record['body'] as String?) ?? '';
                final dataMap = record['data'] is Map
                    ? Map<String, dynamic>.from(record['data'] as Map)
                    : <String, dynamic>{};
                final type = (record['type'] as String?) ?? 'info';

                if (!_shouldSkipDuplicate(
                  notificationId: record['id']?.toString(),
                  type: type,
                  title: title,
                  body: body,
                )) {
                  final imgUrl =
                      (record['image_url'] as String?) ??
                      (dataMap['image_url'] as String?);
                  final payloadJson = jsonEncode({
                    'type': type,
                    'notification_id': id,
                    ...dataMap,
                  });

                  showLocalNotification(
                    id: id,
                    title: title,
                    body: body,
                    payload: payloadJson,
                    imageUrl: (imgUrl?.trim().isEmpty ?? true)
                        ? null
                        : imgUrl!.trim(),
                  );
                }

                _ref.invalidate(notificationsProvider);
                _ref.invalidate(unreadNotificationsProvider);
                if (type == 'chat') {
                  _ref.invalidate(chatConversationsProvider);
                  _ref.invalidate(unreadChatCountProvider);
                } else if (type == 'invoice_tracking') {
                  _ref.invalidate(invoiceRequestsProvider);
                  _ref.invalidate(trackingEventsProvider);
                }
              }
            },
          )
          .subscribe();
    } catch (e) {
      dev.log('Realtime notifications subscription error: $e');
    }
  }

  Future<Uint8List?> _downloadImageBytes(String url) async {
    if (kIsWeb) return null;
    final uri = Uri.tryParse(url);
    if (uri == null || (!uri.isScheme('http') && !uri.isScheme('https'))) {
      return null;
    }
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 4);
    try {
      final req = await client.getUrl(uri).timeout(const Duration(seconds: 4));
      final res = await req.close().timeout(const Duration(seconds: 5));
      if (res.statusCode != 200) return null;
      final builder = BytesBuilder(copy: false);
      await for (final chunk in res) {
        builder.add(chunk);
        if (builder.length > 4 * 1024 * 1024) return null;
      }
      final bytes = builder.takeBytes();
      return bytes.isEmpty ? null : bytes;
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  /// إظهار إشعار محلي منبثق فوري (Heads-up Notification) مع دعم الصور (BigPicture)
  Future<void> showLocalNotification({
    required int id,
    required String title,
    required String body,
    String? payload,
    String? icon,
    String? imageUrl,
  }) async {
    try {
      StyleInformation? styleInfo;
      if (imageUrl != null && imageUrl.trim().isNotEmpty) {
        final bytes = await _downloadImageBytes(imageUrl.trim());
        if (bytes != null) {
          final bitmap = ByteArrayAndroidBitmap(bytes);
          styleInfo = BigPictureStyleInformation(
            bitmap,
            largeIcon: bitmap,
            contentTitle: title,
            summaryText: body,
          );
        }
      }

      await _local.show(
        id: id,
        title: title,
        body: body,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            _channel.id,
            _channel.name,
            channelDescription: _channel.description,
            icon: icon ?? '@mipmap/ic_launcher',
            styleInformation: styleInfo,
            importance: Importance.max,
            priority: Priority.high,
            playSound: true,
            enableVibration: true,
          ),
        ),
        payload: payload,
      );
    } catch (e) {
      dev.log('Error showing notification: $e');
    }
  }

  /// توجيه المستخدم للصفحة المرتبطة بالإشعار عند الضغط عليه
  void _onNotificationTapped(String? payload) {
    dev.log('Notification tapped: $payload');
    try {
      final router = _ref.read(routerProvider);
      final profile = _ref.read(currentProfileProvider);

      Map<String, dynamic> data = const {};
      String type = payload ?? '';
      if (payload != null && payload.trim().startsWith('{')) {
        final decoded = jsonDecode(payload);
        if (decoded is Map) {
          data = Map<String, dynamic>.from(decoded);
          type = (data['type'] as String?) ?? '';
        }
      }

      if (type == 'chat' && data['conversation_id'] != null) {
        router.push('/chat/${data['conversation_id']}');
        return;
      } else if (type == 'invoice_tracking') {
        if (profile?.isCustomer == true) {
          router.go('/customer-requests');
          return;
        }
        if (data['invoice_id'] != null) {
          router.push('/invoice/${data['invoice_id']}');
          return;
        }
      } else if (type == 'invoice_request') {
        if (profile?.isAdmin == true) {
          router.go('/orders?tab=requests');
          return;
        }
        if (profile?.isDistributor == true) {
          router.push('/invoice-requests');
          return;
        }
      } else if (type == 'invoice_request_update' ||
          type == 'invoice_request_converted') {
        if (profile?.isCustomer == true) {
          router.go('/customer-requests');
          return;
        }
      } else if (type == 'offer' ||
          type == 'line_activated' ||
          type == 'nearby_distributor') {
        if (profile?.isCustomer == true) {
          router.go('/customer-home');
          return;
        }
      } else if (data['invoice_id'] != null) {
        router.push('/invoice/${data['invoice_id']}');
        return;
      }

      router.push('/notifications');
    } catch (e) {
      dev.log('Navigation on notification tapped error: $e');
    }
  }

  /// مزامنة الـ Token والاشتراك بالمواضيع حسب الدور
  Future<String?> syncToken([String? role]) async {
    try {
      // ignore: deprecated_member_use
      final token = await _fcm.getToken();
      if (token != null) {
        dev.log('FCM Device Token: $token');
        await _ref.read(authRepositoryProvider).saveFcmToken(token);
      }

      if (role != null) {
        if (role == 'admin') {
          await _fcm.subscribeToTopic('admins');
          await _fcm.unsubscribeFromTopic('distributors');
          await _fcm.unsubscribeFromTopic('customers');
        } else if (role == 'customer') {
          await _fcm.subscribeToTopic('customers');
          await _fcm.unsubscribeFromTopic('admins');
          await _fcm.unsubscribeFromTopic('distributors');
        } else {
          await _fcm.subscribeToTopic('distributors');
          await _fcm.unsubscribeFromTopic('admins');
          await _fcm.unsubscribeFromTopic('customers');
        }
      }
      return token;
    } catch (e) {
      dev.log('Error syncing FCM token: $e');
      return null;
    }
  }

  /// استدعاء دالة Supabase Edge لإرسال إشعار Push فعلي (يعمل والتطبيق مغلق)
  Future<void> sendPushNotification({
    required String title,
    required String body,
    String targetRole = 'all',
    String? recipientId,
    String type = 'info',
    Map<String, dynamic>? data,
  }) async {
    try {
      final client = _ref.read(supabaseClientProvider);
      await client.functions.invoke(
        'send-push-notification',
        body: {
          'record': {
            'title': title,
            'body': body,
            'target_role': targetRole,
            'recipient_id': ?recipientId,
            'type': type,
            'data': ?data,
          },
        },
      );
    } catch (e) {
      dev.log('sendPushNotification error: $e');
    }
  }
}
