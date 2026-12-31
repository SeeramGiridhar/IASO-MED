import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'config.dart';

/// Shared HTTPS client for Vercel serverless endpoints (`/api/analyze`, `/api/chat`).
/// Automatically attaches the authenticated user's Supabase JWT Bearer token.
class IasoApiClient {
  final String baseUrl;
  final http.Client _client;

  IasoApiClient({
    this.baseUrl = AppConfig.apiBaseUrl,
    http.Client? client,
  }) : _client = client ?? http.Client();

  Map<String, String> _buildHeaders() {
    final headers = <String, String>{
      'Content-Type': 'application/json',
    };
    final token = Supabase.instance.client.auth.currentSession?.accessToken;
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  /// Sends a report image/PDF (base64) to `/api/analyze`.
  Future<Map<String, dynamic>> analyzeReport({
    required String base64Data,
    required String mimeType,
    String preferredLanguage = 'en',
  }) async {
    final uri = Uri.parse('$baseUrl/api/analyze');
    final res = await _client.post(
      uri,
      headers: _buildHeaders(),
      body: jsonEncode({
        'base64Data': base64Data,
        'mimeType': mimeType,
        'preferredLanguage': preferredLanguage,
      }),
    );

    final decoded = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception(decoded['error'] ?? 'Analysis failed (HTTP ${res.statusCode})');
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
    final res = await _client.post(
      uri,
      headers: _buildHeaders(),
      body: jsonEncode({
        'message': message,
        'history': history,
        'preferredLanguage': preferredLanguage,
      }),
    );

    final decoded = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception(decoded['error'] ?? 'Chat failed (HTTP ${res.statusCode})');
    }
    return (decoded['text'] ?? '').toString();
  }
}
