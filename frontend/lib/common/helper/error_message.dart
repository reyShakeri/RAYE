import '../../services/raye_socket_client.dart';

/// Converts low-level socket and API failures into messages suitable for the UI.
String rayeErrorMessage(
  Object error, {
  required String fallback,
}) {
  if (error is RayeApiException) {
    final code = error.code.toUpperCase();
    final message = error.message.trim();

    if (code == 'UNKNOWN_ACTION' ||
        code == 'UNKNOWN_ERROR' ||
        code == 'SERVER_ERROR' ||
        message.toLowerCase().contains('unsupported action')) {
      return fallback;
    }

    if (message.isNotEmpty) return message;
  }

  if (error is RayeSocketException) {
    return 'Unable to connect to the server. Please try again.';
  }

  return fallback;
}
