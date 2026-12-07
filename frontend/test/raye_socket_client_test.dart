import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:raye/services/raye_socket_client.dart';

void main() {
  late ServerSocket server;

  setUp(() async {
    server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
  });

  tearDown(() async {
    await server.close();
  });

  test('matches concurrent responses by requestId, not arrival order', () async {
    final received = <Map<String, dynamic>>[];

    server.listen((connection) {
      connection
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen((line) {
        received.add(jsonDecode(line) as Map<String, dynamic>);
        if (received.length == 2) {
          for (final request in received.reversed) {
            connection.write(
              '${jsonEncode(<String, dynamic>{
                'requestId': request['requestId'],
                'success': true,
                'data': <String, dynamic>{'action': request['action']},
                'error': null,
              })}\n',
            );
          }
        }
      });
    });

    final client = RayeSocketClient(
      host: InternetAddress.loopbackIPv4.address,
      port: server.port,
    );
    addTearDown(client.close);

    final responses = await Future.wait<dynamic>([
      client.request('test.first'),
      client.request('test.second'),
    ]);

    expect((responses[0] as Map<String, dynamic>)['action'], 'test.first');
    expect((responses[1] as Map<String, dynamic>)['action'], 'test.second');
  });

  test('converts an API error response into RayeApiException', () async {
    server.listen((connection) {
      connection
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen((line) {
        final request = jsonDecode(line) as Map<String, dynamic>;
        connection.write(
          '${jsonEncode(<String, dynamic>{
            'requestId': request['requestId'],
            'success': false,
            'data': null,
            'error': <String, dynamic>{
              'code': 'INVALID_CREDENTIALS',
              'message': 'Username/email or password is incorrect.',
            },
          })}\n',
        );
      });
    });

    final client = RayeSocketClient(
      host: InternetAddress.loopbackIPv4.address,
      port: server.port,
    );
    addTearDown(client.close);

    await expectLater(
      client.request('auth.login'),
      throwsA(
        isA<RayeApiException>().having(
          (error) => error.code,
          'code',
          'INVALID_CREDENTIALS',
        ),
      ),
    );
  });
}
