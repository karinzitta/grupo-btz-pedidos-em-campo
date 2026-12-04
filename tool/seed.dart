import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';

import 'src/seed_data.dart';
import 'src/seeder.dart';

const _baseUrl = 'https://ws-teste-mobile.grupobtz.com.br/api/v1';
const _placeholderKey = 'paste-your-x-api-key-here';

Future<void> main(List<String> args) async {
  if (args.any((arg) => arg != '--dry-run')) {
    stderr.writeln('Usage: dart run tool/seed.dart [--dry-run]');
    exitCode = 64;
    return;
  }
  final dryRun = args.contains('--dry-run');

  try {
    final dio = Dio(
      BaseOptions(
        baseUrl: _baseUrl,
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 15),
        headers: {
          'Accept': 'application/json',
          if (!dryRun) 'X-Api-Key': _readApiKey(),
        },
      ),
    );
    await Seeder(dio).run(dryRun: dryRun);
    if (dryRun) return;
    stdout.writeln(
      '\nApp logins (password for both: $demoPassword):\n'
      '  admin@example.com\n'
      '  seller@example.com',
    );
  } on SeedFailure catch (failure) {
    stderr.writeln(failure.message);
    exitCode = 1;
  } on DioException catch (error) {
    stderr.writeln(
      'Network error (${error.type.name}): ${error.message ?? error.error}',
    );
    exitCode = 1;
  }
}

String _readApiKey() {
  final file = File('env.json');
  if (!file.existsSync()) {
    throw const SeedFailure(
      'env.json not found. Run this from the app folder after copying '
      'env.example.json to env.json.',
    );
  }
  final Object? env;
  try {
    env = jsonDecode(file.readAsStringSync());
  } on FormatException catch (error) {
    throw SeedFailure('env.json is not valid JSON: ${error.message}');
  }
  final key = env is Map<String, Object?> ? env['API_KEY'] : null;
  if (key is! String || key.isEmpty || key == _placeholderKey) {
    throw const SeedFailure('Set a real API_KEY in env.json first.');
  }
  return key;
}
