import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Error raised when the TCP connection or the RAYE socket protocol fails.
class RayeSocketException implements Exception {
  const RayeSocketException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Error returned by the Java backend for an unsuccessful API request.
class RayeApiException implements Exception {
  const RayeApiException({required this.code, required this.message});

  final String code;
  final String message;

  @override
  String toString() => '$code: $message';
}

/// TCP client for the RAYE newline-delimited JSON (NDJSON) protocol.
///
/// A single connection can carry multiple requests. Responses are matched to
/// their requests by `requestId`, so callers do not depend on response order.
class RayeSocketClient {
  RayeSocketClient({
    String? host,
    int? port,
    this.connectTimeout = const Duration(seconds: 8),
    this.requestTimeout = const Duration(seconds: 15),
  }) : host = host ?? _configuredHost,
       port = port ?? _configuredPort;

  static const String _hostOverride = String.fromEnvironment(
    'RAYE_SERVER_HOST',
    defaultValue: '',
  );
  static const int _configuredPort = int.fromEnvironment(
    'RAYE_SERVER_PORT',
    defaultValue: 5050,
  );

  static String get _configuredHost {
    if (_hostOverride.isNotEmpty) return _hostOverride;
    // Android Emulator reaches the host computer through 10.0.2.2.
    // iOS Simulator and desktop applications can use the loopback address.
    return Platform.isAndroid ? '10.0.2.2' : '127.0.0.1';
  }

  final String host;
  final int port;
  final Duration connectTimeout;
  final Duration requestTimeout;

  Socket? _socket;
  StreamSubscription<String>? _subscription;
  Future<void>? _connecting;
  final Map<String, Completer<dynamic>> _pending =
      <String, Completer<dynamic>>{};
  int _requestCounter = 0;
  bool _disposed = false;

  bool get isConnected => _socket != null;

  Future<void> connect() async {
    if (_disposed) {
      throw const RayeSocketException('The socket client has been closed.');
    }
    if (_socket != null) return;

    final activeConnection = _connecting;
    if (activeConnection != null) {
      await activeConnection;
      return;
    }

    final connection = _openConnection();
    _connecting = connection;
    try {
      await connection;
    } finally {
      if (identical(_connecting, connection)) _connecting = null;
    }
  }

  Future<void> _openConnection() async {
    try {
      final socket = await Socket.connect(host, port, timeout: connectTimeout);
      if (_disposed) {
        socket.destroy();
        throw const RayeSocketException('The socket client has been closed.');
      }

      _socket = socket;
      _subscription = socket
          .cast<List<int>>()
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen(
            _handleLine,
            onError: _handleSocketError,
            onDone: _handleSocketDone,
            cancelOnError: true,
          );
    } on RayeSocketException {
      rethrow;
    } catch (error) {
      throw RayeSocketException(
        'Could not connect to RAYE server at $host:$port ($error).',
      );
    }
  }

  /// Sends one action and returns the response's `data` value.
  Future<dynamic> request(
    String action, {
    Map<String, dynamic> payload = const <String, dynamic>{},
    String? token,
  }) async {
    await connect();
    final socket = _socket;
    if (socket == null) {
      throw const RayeSocketException('The socket connection is not active.');
    }

    final requestId =
        '${DateTime.now().microsecondsSinceEpoch}-${++_requestCounter}';
    final completer = Completer<dynamic>();
    _pending[requestId] = completer;

    final envelope = <String, dynamic>{
      'requestId': requestId,
      'action': action,
      'payload': payload,
    };
    if (token != null && token.isNotEmpty) envelope['token'] = token;

    final responseFuture = completer.future.timeout(requestTimeout);
    try {
      socket.write('${jsonEncode(envelope)}\n');
      await socket.flush();
    } catch (error) {
      _pending.remove(requestId);
      if (!completer.isCompleted) completer.completeError(error);
      try {
        await responseFuture;
      } catch (_) {
        // Consume the pending future's error before returning the send failure.
      }
      throw RayeSocketException(
        'Could not send "$action" to the server ($error).',
      );
    }

    try {
      return await responseFuture;
    } on TimeoutException {
      _pending.remove(requestId);
      throw RayeSocketException(
        'The server did not respond to "$action" within '
        '${requestTimeout.inSeconds} seconds.',
      );
    } catch (_) {
      _pending.remove(requestId);
      rethrow;
    }
  }

  void _handleLine(String line) {
    if (line.trim().isEmpty) return;

    try {
      final decoded = jsonDecode(line);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Response must be a JSON object.');
      }

      final requestId = decoded['requestId']?.toString();
      if (requestId == null) {
        final error = decoded['error'];
        if (error is Map) {
          _failPending(
            RayeApiException(
              code: error['code']?.toString() ?? 'SERVER_ERROR',
              message:
                  error['message']?.toString() ??
                  'The server rejected the connection.',
            ),
          );
        }
        return;
      }
      final completer = _pending.remove(requestId);
      if (completer == null || completer.isCompleted) return;

      if (decoded['success'] == true) {
        completer.complete(decoded['data']);
        return;
      }

      final error = decoded['error'];
      final errorMap = error is Map<String, dynamic>
          ? error
          : const <String, dynamic>{};
      completer.completeError(
        RayeApiException(
          code: errorMap['code']?.toString() ?? 'UNKNOWN_ERROR',
          message:
              errorMap['message']?.toString() ??
              'The server could not complete the request.',
        ),
      );
    } catch (error) {
      _failPending(
        RayeSocketException(
          'The server returned an invalid response ($error).',
        ),
      );
      _socket?.destroy();
      _socket = null;
      _subscription = null;
    }
  }

  void _handleSocketError(Object error, [StackTrace? stackTrace]) {
    _handleDisconnect(
      RayeSocketException('The connection to the RAYE server failed ($error).'),
    );
  }

  void _handleSocketDone() {
    _handleDisconnect(
      const RayeSocketException('The RAYE server closed the connection.'),
    );
  }

  void _handleDisconnect(Object error) {
    _socket = null;
    _subscription = null;
    _failPending(error);
  }

  void _failPending(Object error) {
    final pending = _pending.values.toList(growable: false);
    _pending.clear();
    for (final completer in pending) {
      if (!completer.isCompleted) completer.completeError(error);
    }
  }

  Future<void> close() async {
    if (_disposed) return;
    _disposed = true;
    _failPending(
      const RayeSocketException('The socket client has been closed.'),
    );
    await _subscription?.cancel();
    _subscription = null;
    _socket?.destroy();
    _socket = null;
  }
}
