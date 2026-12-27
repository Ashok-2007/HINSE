import 'package:flutter_local_notifications/flutter_local_notifications.dart';


/// Ongoing foreground-service notification and in-app/push-style alerts.
///
/// On Android this uses [FlutterLocalNotificationsPlugin] with a low-importance
/// ongoing channel. A real foreground service (started via the platform
/// foreground-service API) is what keeps GPS alive in the background; the
/// notification shown here is the user-facing one tied to that service.
/// See `LocationService` for the streaming lifecycle.
class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  static const String _channelId = 'hinse_location';
  static const String _channelName = 'HINSE location tracking';
  static const String _channelDescription =
      'Keeps GPS sharing active during a match';

  static const int _ongoingId = 9001;
  static const int _alertId = 9002;

  Future<void> initialize() async {
    if (_initialized) return;
    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(),
    );
    await _plugin.initialize(settings);
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await android?.requestNotificationsPermission();
    _initialized = true;
  }

  /// Shows the persistent "HINSE is sharing your location" notification.
  Future<void> showOngoingNotification({
    String title = 'HINSE is sharing your location',
    String body = 'Stay safe — keep the app in the background while running.',
  }) async {
    await initialize();
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: _channelDescription,
        importance: Importance.low,
        priority: Priority.low,
        ongoing: true,
        showWhen: false,
      ),
    );
    await _plugin.show(_ongoingId, title, body, details);
  }

  /// Updates the ongoing notification (e.g. elapsed time or "ping incoming").
  Future<void> updateOngoingNotification({
    String title = 'HINSE is sharing your location',
    String body = 'Stay safe — keep the app in the background while running.',
  }) async {
    await initialize();
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: _channelDescription,
        importance: Importance.low,
        priority: Priority.low,
        ongoing: true,
        showWhen: false,
      ),
    );
    await _plugin.show(_ongoingId, title, body, details);
  }

  /// Cancels the ongoing notification when a match ends.
  Future<void> cancelOngoingNotification() async {
    await _plugin.cancel(_ongoingId);
  }

  /// Shows a local alert (e.g. "You were just pinged!" or catch confirmation).
  Future<void> showAlert(String title, String body) async {
    await initialize();
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        'HINSE alerts',
        channelDescription: _channelDescription,
        importance: Importance.high,
        priority: Priority.high,
      ),
    );
    await _plugin.show(_alertId, title, body, details);
  }

  /// Cancels all alerts and the ongoing notification (match ended).
  Future<void> reset() async {
    await _plugin.cancel(_alertId);
    await cancelOngoingNotification();
  }
}