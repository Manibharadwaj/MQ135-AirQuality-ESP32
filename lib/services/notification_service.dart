import 'dart:convert';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mailer/mailer.dart' as mailer;
import 'package:mailer/smtp_server.dart' as smtp;

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FlutterLocalNotificationsPlugin _fln =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;

    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    final darwin = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
      // onDidReceiveLocalNotification can be handled if needed
    );
    final settings = InitializationSettings(android: android, iOS: darwin);

    await _fln.initialize(settings,
        onDidReceiveNotificationResponse: (NotificationResponse response) {
      // handle tapped notification if needed
    });
    _initialized = true;
  }

  Future<void> showNotification(
      {required String title, required String body}) async {
    await init();

    const androidDetails = AndroidNotificationDetails(
      'mq135_alerts',
      'MQ-135 Alerts',
      channelDescription: 'Notifications for high gas/AQI alerts',
      importance: Importance.max,
      priority: Priority.high,
      ticker: 'ticker',
    );
    final darwinDetails = DarwinNotificationDetails();
    final platform =
        NotificationDetails(android: androidDetails, iOS: darwinDetails);
    final id = DateTime.now().millisecondsSinceEpoch.remainder(100000);
    try {
      print(
          '[NotificationService] Showing local notification (id=$id): $title - $body');
      await _fln.show(id, title, body, platform);
    } catch (e) {
      print('[NotificationService] Error showing local notification: $e');
    }
  }

  Future<bool> arePermissionsGranted() async {
    await init();
    // getNotificationAppLaunchDetails does not return permission state reliably across platforms
    await _fln.getNotificationAppLaunchDetails();
    return true;
  }

  Future<void> sendWebhook(Map<String, dynamic> payload) async {
    final prefs = await SharedPreferences.getInstance();
    final url = prefs.getString('webhook_url') ?? '';
    final enabled = prefs.getBool('webhook_enabled') ?? false;
    if (!enabled || url.isEmpty) return;

    try {
      print(
          '[NotificationService] Sending webhook to $url with payload: ${jsonEncode(payload)}');
      await http.post(Uri.parse(url), body: jsonEncode(payload), headers: {
        'Content-Type': 'application/json'
      }).timeout(const Duration(seconds: 8));
      print('[NotificationService] Webhook POST succeeded');
    } catch (_) {
      print('[NotificationService] Webhook POST failed: $_');
      // ignore errors for now; app shows local notification regardless
    }
  }

  Future<void> sendEmail(Map<String, dynamic> payload,
      {String? subject}) async {
    final prefs = await SharedPreferences.getInstance();
    final enabled = prefs.getBool('email_enabled') ?? false;
    final recipient = prefs.getString('email_recipient') ?? '';
    if (!enabled || recipient.isEmpty) return;

    final host = prefs.getString('smtp_host') ?? '';
    final port = prefs.getInt('smtp_port') ?? 587;
    final username = prefs.getString('smtp_user') ?? '';
    final password = prefs.getString('smtp_pass') ?? '';
    final from = prefs.getString('smtp_from') ?? username;
    if (host.isEmpty || username.isEmpty || password.isEmpty) return;

    try {
      final smtpServer = smtp.SmtpServer(host,
          port: port,
          username: username,
          password: password,
          ignoreBadCertificate: true);

      final message = mailer.Message()
        ..from = mailer.Address(from)
        ..recipients.add(recipient)
        ..subject = subject ?? 'MQ-135 Alert'
        ..text = jsonEncode(payload);

      print(
          '[NotificationService] Sending email to $recipient via $host:$port (from $from)');
      final sendReport = await mailer.send(message, smtpServer);
      print('[NotificationService] Email send result: $sendReport');
    } catch (_) {
      print('[NotificationService] Email send failed: $_');
      // ignore
    }
  }
}
