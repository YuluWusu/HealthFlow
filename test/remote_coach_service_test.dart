import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:healthcare/services/api_config.dart';
import 'package:healthcare/services/remote_coach_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('ApiConfig.normalizeBaseUrl', () {
    test('accepts HTTPS and strips trailing slashes', () {
      expect(
        ApiConfig.normalizeBaseUrl(
          'https://healthflow-api.example.workers.dev///',
        ),
        'https://healthflow-api.example.workers.dev',
      );
    });

    test('allows HTTP only for localhost / loopback dev hosts', () {
      expect(
        ApiConfig.normalizeBaseUrl('http://127.0.0.1:8787/'),
        'http://127.0.0.1:8787',
      );
      expect(ApiConfig.normalizeBaseUrl('http://insecure.example.com'), isNull);
      expect(ApiConfig.normalizeBaseUrl('   '), isNull);
    });
  });

  group('RemoteCoachService', () {
    test(
      'posts to Worker endpoint with Bearer token and returns normalized text',
      () async {
        late Uri capturedUri;
        late Map<String, String> capturedHeaders;
        late Map<String, dynamic> capturedBody;

        final client = MockClient((request) async {
          capturedUri = request.url;
          capturedHeaders = request.headers;
          capturedBody = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({
              'text': 'BMI của bạn đang ở mức tham khảo.',
              'model': 'gemini-3-flash-preview',
              'finishReason': 'STOP',
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        });

        final reply = await RemoteCoachService.ask(
          question: 'BMI là gì?',
          dataSummary: 'BMI: 21.5',
          history: const [(fromUser: true, text: 'Xin chào')],
          completeResponse: true,
          client: client,
          baseUrlOverride: 'https://proxy.example.workers.dev/',
          idTokenProvider: () async => 'firebase-id-token-123',
        );

        expect(reply, 'BMI của bạn đang ở mức tham khảo.');
        expect(
          capturedUri.toString(),
          'https://proxy.example.workers.dev/api/v1/gemini/generate',
        );
        expect(
          capturedHeaders['Authorization'],
          'Bearer firebase-id-token-123',
        );
        expect(capturedHeaders.containsKey('x-goog-api-key'), isFalse);
        expect(capturedBody['question'], 'BMI là gì?');
        expect(capturedBody['completeResponse'], isTrue);
        expect(capturedBody['history'], [
          {'fromUser': true, 'text': 'Xin chào'},
        ]);
      },
    );

    test('returns null when Firebase ID token is missing', () async {
      var called = false;
      final client = MockClient((_) async {
        called = true;
        return http.Response('{}', 200);
      });

      final reply = await RemoteCoachService.ask(
        question: 'Xin chào',
        dataSummary: 'Chưa có số liệu.',
        client: client,
        baseUrlOverride: 'https://proxy.example.workers.dev',
        idTokenProvider: () async => null,
      );

      expect(reply, isNull);
      expect(called, isFalse);
    });

    test('returns null on Worker HTTP error to allow local fallback', () async {
      final client = MockClient(
        (_) async => http.Response('{"error":{"code":"rate_limited"}}', 429),
      );

      final reply = await RemoteCoachService.ask(
        question: 'Xin chào',
        dataSummary: 'BMI: 22',
        client: client,
        baseUrlOverride: 'https://proxy.example.workers.dev',
        idTokenProvider: () async => 'token',
      );

      expect(reply, isNull);
    });
  });
}
