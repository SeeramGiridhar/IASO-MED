import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'config.dart';

/// Shared HTTPS client for Vercel serverless endpoints (`/api/analyze`, `/api/chat`).
/// Automatically attaches the authenticated user's Supabase JWT Bearer token and enforces timeouts.
class IasoApiClient {
  /// Shared singleton client to reuse HTTP keep-alive TCP/TLS connections across tabs.
  static final IasoApiClient shared = IasoApiClient();

  final String baseUrl;
  final http.Client _client;
  final Duration chatTimeout;
  final Duration analyzeTimeout;
  final String? Function()? _tokenProvider;

  IasoApiClient({
    this.baseUrl = AppConfig.apiBaseUrl,
    http.Client? client,
    this.chatTimeout = const Duration(seconds: 25),
    this.analyzeTimeout = const Duration(seconds: 45),
    String? Function()? tokenProvider,
  })  : _client = client ?? http.Client(),
        _tokenProvider = tokenProvider;

  Map<String, String> _buildHeaders() {
    final headers = <String, String>{
      'Content-Type': 'application/json',
    };
    final token = _tokenProvider != null
        ? _tokenProvider()
        : Supabase.instance.client.auth.currentSession?.accessToken;
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  Map<String, dynamic> _decodeJsonObject(String body) {
    try {
      final parsed = jsonDecode(body);
      if (parsed is Map<String, dynamic>) return parsed;
    } catch (_) {
      // Non-JSON responses (e.g. HTML 502/504 gateway pages) fall through cleanly.
    }
    return const <String, dynamic>{};
  }

  String _friendlyError(int statusCode, Map<String, dynamic> decoded, String action) {
    final msg = decoded['error']?.toString().trim();
    if (msg != null && msg.isNotEmpty) return msg;
    if (statusCode == 401) return 'Your session expired. Please sign in again.';
    if (statusCode == 413) {
      return 'File exceeds the 3.0 MB AI analysis limit. Please upload a smaller image or PDF.';
    }
    if (statusCode == 429 || statusCode == 503 || statusCode == 504) {
      return 'IASO AI is temporarily busy. Please try again in a few seconds.';
    }
    return '$action failed (HTTP $statusCode)';
  }

  Future<http.Response> _postWithTimeout(
    Uri uri,
    Map<String, dynamic> payload,
    Duration timeout,
    String actionLabel,
  ) async {
    try {
      return await _client
          .post(uri, headers: _buildHeaders(), body: jsonEncode(payload))
          .timeout(timeout);
    } on TimeoutException {
      throw Exception('$actionLabel timed out. Please try again in a few seconds.');
    } on SocketException {
      throw Exception('Network error. Please check your internet connection.');
    } on TlsException {
      throw Exception('Secure connection failed. Please check your internet connection.');
    } on http.ClientException {
      throw Exception('Network error. Please check your internet connection.');
    }
  }

  /// Sends a report image/PDF (base64) to `/api/analyze`.
  Future<Map<String, dynamic>> analyzeReport({
    required String base64Data,
    required String mimeType,
    String preferredLanguage = 'en',
  }) async {
    final uri = Uri.parse('$baseUrl/api/analyze');
    final res = await _postWithTimeout(
      uri,
      {
        'base64Data': base64Data,
        'mimeType': mimeType,
        'preferredLanguage': preferredLanguage,
      },
      analyzeTimeout,
      'AI analysis',
    );

    final decoded = _decodeJsonObject(res.body);
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception(_friendlyError(res.statusCode, decoded, 'Analysis'));
    }
    if (decoded.isEmpty) {
      throw Exception('Invalid response received from AI analysis service.');
    }
    return decoded;
  }

  /// Sends a health question to `/api/chat` (`en`, `te-en`, `te`, `hi`).
  Future<String> sendChatMessage({
    required String message,
    String history = '',
    String preferredLanguage = 'en',
  }) async {
    final uri = Uri.parse('$baseUrl/api/chat');
    final res = await _postWithTimeout(
      uri,
      {
        'message': message,
        'history': history,
        'preferredLanguage': preferredLanguage,
      },
      chatTimeout,
      'AI chat response',
    );

    final decoded = _decodeJsonObject(res.body);
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception(_friendlyError(res.statusCode, decoded, 'Chat'));
    }
    return (decoded['text'] ?? '').toString();
  }
}
