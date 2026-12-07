import 'dart:io';

import 'package:dio/dio.dart';

import 'src/env.dart';
import 'src/seed_data.dart';
import 'src/seeder.dart';

Future<void> main(List<String> args) async {
  if (args.any((arg) => arg != '--dry-run')) {
    stderr.writeln('Usage: dart run tool/seed.dart [--dry-run]');
    exitCode = 64;
    return;
  }
  final dryRun = args.contains('--dry-run');

  try {
    final dio = buildApiClient(apiKey: dryRun ? null : readApiKey());
    await Seeder(dio).run(dryRun: dryRun);
    if (dryRun) return;
    stdout.writeln(
      '\nApp logins (password for both: $demoPassword):\n'
      '  admin@example.com\n'
      '  seller@example.com',
    );
  } on ToolFailure catch (failure) {
    stderr.writeln(failure.message);
    exitCode = 1;
  } on DioException catch (error) {
    stderr.writeln(
      'Network error (${error.type.name}): ${error.message ?? error.error}',
    );
    exitCode = 1;
  }
}
