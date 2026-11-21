import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/weather_report.dart';
import 'run_analysis_service.dart';

class WeatherService {
  WeatherService({
    http.Client? client,
    String? baseUrl,
    Future<String?> Function()? tokenProvider,
  })  : _client = client ?? http.Client(),
        _baseUrl = RunAnalysisService.normalizeBaseUrl(
          baseUrl ?? RunAnalysisService.baseUrl,
        ),
        _tokenProvider = tokenProvider;

  final http.Client _client;
  final String _baseUrl;
  final Future<String?> Function()? _tokenProvider;

  void close() => _client.close();

  Future<WeatherReport> fetchWeather({
    required double latitude,
    required double longitude,
    required String language,
  }) async {
    late final http.Response response;
    try {
      response = await _client
          .post(
            Uri.parse('$_baseUrl/api/v1/weather'),
            headers: await _headers(),
            body: jsonEncode({
              'latitude': latitude,
              'longitude': longitude,
              'language': language,
            }),
          )
          .timeout(const Duration(seconds: 65));
    } on Exception catch (error) {
      throw WeatherServiceException(cause: error);
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw WeatherServiceException(statusCode: response.statusCode);
    }
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Expected a weather object.');
      }
      return WeatherReport.fromJson(decoded);
    } on FormatException catch (error) {
      throw WeatherServiceException(cause: error);
    }
  }

  Future<Map<String, String>> _headers() async {
    final headers = <String, String>{'Content-Type': 'application/json'};
    final token = await _tokenProvider?.call();
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }
}

class WeatherServiceException implements Exception {
  const WeatherServiceException({this.statusCode, this.cause});

  final int? statusCode;
  final Object? cause;

  @override
  String toString() => 'Weather request failed '
      '(HTTP ${statusCode ?? 'connection/response error'}).';
}
