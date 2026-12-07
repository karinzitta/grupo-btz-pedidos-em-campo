import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';

const apiBaseUrl = 'https://ws-teste-mobile.grupobtz.com.br/api/v1';
const _placeholderKey = 'paste-your-x-api-key-here';

class ToolFailure implements Exception {
  const ToolFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

String readApiKey() {
  final file = File('env.json');
  if (!file.existsSync()) {
    throw const ToolFailure(
      'env.json not found. Run this from the app folder after copying '
      'env.example.json to env.json.',
    );
  }
  final Object? env;
  try {
    env = jsonDecode(file.readAsStringSync());
  } on FormatException catch (error) {
    throw ToolFailure('env.json is not valid JSON: ${error.message}');
  }
  final key = env is Map<String, Object?> ? env['API_KEY'] : null;
  if (key is! String || key.isEmpty || key == _placeholderKey) {
    throw const ToolFailure('Set a real API_KEY in env.json first.');
  }
  return key;
}

Dio buildApiClient({String? apiKey}) => Dio(
  BaseOptions(
    baseUrl: apiBaseUrl,
    connectTimeout: const Duration(seconds: 15),
    receiveTimeout: const Duration(seconds: 15),
    headers: {'Accept': 'application/json', 'X-Api-Key': ?apiKey},
  ),
);
