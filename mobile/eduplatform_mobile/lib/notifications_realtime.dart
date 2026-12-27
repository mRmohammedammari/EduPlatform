import 'dart:async';
import 'dart:math';

import 'package:signalr_netcore/iretry_policy.dart';
import 'package:signalr_netcore/signalr_client.dart';

import 'api_service.dart';

/// Keeps a SignalR connection to the notifications hub and exposes pushed notifications.
class NotificationsRealtime {
  NotificationsRealtime(this._api);

  final ApiService _api;
  final _controller = StreamController<AppNotification>.broadcast();
  HubConnection? _connection;
  Timer? _restartTimer;
  int _failedStarts = 0;
  bool _disposed = false;

  Stream<AppNotification> get notifications => _controller.stream;

  Future<void> start() async {
    if (_disposed) return;
    final connection = _connection ??= _build();
    if (connection.state != HubConnectionState.Disconnected) return;
    try {
      await connection.start();
      _failedStarts = 0;
    } catch (_) {
      _scheduleRestart();
    }
  }

  Future<void> dispose() async {
    _disposed = true;
    _restartTimer?.cancel();
    try {
      await _connection?.stop();
    } catch (_) {}
    await _controller.close();
  }

  HubConnection _build() {
    final connection = HubConnectionBuilder()
        .withUrl(
          _api.notificationsHubUrl,
          options: HttpConnectionOptions(
            accessTokenFactory: _api.realtimeAccessToken,
            requestTimeout: 15000,
          ),
        )
        .withAutomaticReconnect(reconnectPolicy: _UnlimitedRetryPolicy())
        .build();

    connection.on('ReceiveNotification', (arguments) {
      final payload = arguments?.isNotEmpty == true ? arguments!.first : null;
      if (payload is Map && !_controller.isClosed) {
        _controller
            .add(AppNotification.fromJson(Map<String, dynamic>.from(payload)));
      }
    });
    // Automatic reconnect gives up only when the policy returns null; the initial start
    // and post-close cases still need a manual retry.
    connection.onclose(({error}) => _scheduleRestart());
    return connection;
  }

  void _scheduleRestart() {
    if (_disposed || (_restartTimer?.isActive ?? false)) return;
    final delay = Duration(seconds: min(60, 2 << min(_failedStarts++, 5)));
    _restartTimer = Timer(delay, start);
  }
}

class _UnlimitedRetryPolicy implements IRetryPolicy {
  static const _delays = [0, 2000, 5000, 10000];

  @override
  int? nextRetryDelayInMilliseconds(RetryContext retryContext) =>
      retryContext.previousRetryCount < _delays.length
          ? _delays[retryContext.previousRetryCount]
          : 30000;
}
