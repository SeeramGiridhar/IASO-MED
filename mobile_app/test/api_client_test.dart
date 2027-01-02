import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:iaso_med_mobile/core/api_client.dart';

void main() {
  test('sendChatMessage attaches Authorization header and parses text', () async {
    String? seenAuth;
    Map<String, dynamic>? seenBody;

    final mock = MockClient((req) async {
      seenAuth = req.headers['Authorization'];
      seenBody = jsonDecode(req.body) as Map<String, dynamic>;
      return http.Response(jsonEncode({'text': 'Stay hydrated.'}), 200);
    });

    final client = IasoApiClient(
      baseUrl: 'https://iaso-med.vercel.app',
      client: mock,
      tokenProvider: () => 'jwt-123',
    );

    final reply = await client.sendChatMessage(
      message: 'What helps fever?',
      preferredLanguage: 'en',
    );

    expect(reply, 'Stay hydrated.');
    expect(seenAuth, 'Bearer jwt-123');
    expect(seenBody?['message'], 'What helps fever?');
    expect(seenBody?['preferredLanguage'], 'en');
  });

  test('sendChatMessage throws friendly timeout error when request hangs', () async {
    final mock = MockClient((_) async {
      await Future<void>.delayed(const Duration(milliseconds: 200));
      return http.Response(jsonEncode({'text': 'too late'}), 200);
    });

    final client = IasoApiClient(
      baseUrl: 'https://iaso-med.vercel.app',
      client: mock,
      chatTimeout: const Duration(milliseconds: 40),
      tokenProvider: () => 'jwt-123',
    );

    await expectLater(
      client.sendChatMessage(message: 'hello'),
      throwsA(
        isA<Exception>().having(
          (e) => e.toString(),
          'message',
          contains('timed out'),
        ),
      ),
    );
  });

  test('sendChatMessage handles non-JSON 503 HTML gateway error gracefully', () async {
    final mock = MockClient((_) async {
      return http.Response('<html>503 Service Unavailable</html>', 503);
    });

    final client = IasoApiClient(
      baseUrl: 'https://iaso-med.vercel.app',
      client: mock,
      tokenProvider: () => 'jwt-123',
    );

    await expectLater(
      client.sendChatMessage(message: 'hello'),
      throwsA(
        isA<Exception>().having(
          (e) => e.toString(),
          'message',
          contains('temporarily busy'),
        ),
      ),
    );
  });

  test('analyzeReport throws friendly timeout error when analysis stalls', () async {
    final mock = MockClient((_) async {
      await Future<void>.delayed(const Duration(milliseconds: 200));
      return http.Response(jsonEncode({'summary': 'late'}), 200);
    });

    final client = IasoApiClient(
      baseUrl: 'https://iaso-med.vercel.app',
      client: mock,
      analyzeTimeout: const Duration(milliseconds: 40),
      tokenProvider: () => 'jwt-123',
    );

    await expectLater(
      client.analyzeReport(base64Data: 'YWJj', mimeType: 'image/png'),
      throwsA(
        isA<Exception>().having(
          (e) => e.toString(),
          'message',
          contains('timed out'),
        ),
      ),
    );
  });

  test('analyzeReport handles non-JSON 502 response without FormatException', () async {
    final mock = MockClient((_) async {
      return http.Response('Bad Gateway', 502);
    });

    final client = IasoApiClient(
      baseUrl: 'https://iaso-med.vercel.app',
      client: mock,
      tokenProvider: () => 'jwt-123',
    );

    await expectLater(
      client.analyzeReport(base64Data: 'YWJj', mimeType: 'image/png'),
      throwsA(
        isA<Exception>().having(
          (e) => e.toString(),
          'message',
          contains('HTTP 502'),
        ),
      ),
    );
  });

  test('sendChatMessage wraps ClientException into friendly network error', () async {
    final mock = MockClient((_) async {
      throw http.ClientException('Connection reset by peer');
    });

    final client = IasoApiClient(
      baseUrl: 'https://iaso-med.vercel.app',
      client: mock,
      tokenProvider: () => 'jwt-123',
    );

    await expectLater(
      client.sendChatMessage(message: 'hello'),
      throwsA(
        isA<Exception>().having(
          (e) => e.toString(),
          'message',
          contains('Network error'),
        ),
      ),
    );
  });

  test('analyzeReport wraps HandshakeException and HTTP 413 cleanly', () async {
    final tlsMock = MockClient((_) async {
      throw const HandshakeException('TLS failed');
    });
    final tlsClient = IasoApiClient(
      baseUrl: 'https://iaso-med.vercel.app',
      client: tlsMock,
      tokenProvider: () => 'jwt-123',
    );
    await expectLater(
      tlsClient.analyzeReport(base64Data: 'YWJj', mimeType: 'image/png'),
      throwsA(
        isA<Exception>().having(
          (e) => e.toString(),
          'message',
          contains('Secure connection failed'),
        ),
      ),
    );

    final bigMock = MockClient((_) async => http.Response('Payload Too Large', 413));
    final bigClient = IasoApiClient(
      baseUrl: 'https://iaso-med.vercel.app',
      client: bigMock,
      tokenProvider: () => 'jwt-123',
    );
    await expectLater(
      bigClient.analyzeReport(base64Data: 'YWJj', mimeType: 'image/png'),
      throwsA(
        isA<Exception>().having(
          (e) => e.toString(),
          'message',
          contains('3.0 MB'),
        ),
      ),
    );
  });
}
