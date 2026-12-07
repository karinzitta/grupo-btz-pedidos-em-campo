import 'dart:io';

import 'package:dio/dio.dart';

import 'src/adb.dart';
import 'src/capture_session.dart';
import 'src/demo_server.dart';
import 'src/env.dart';
import 'src/media.dart';
import 'src/seeder.dart';

const _usage = '''
Drives the app on a connected Android phone, takes the README screenshots and
records the demo GIF.

  dart run tool/capture.dart [options]
  dart run tool/capture.dart dump      print what is on the phone screen

Options:
  --out <dir>          where docs/ lives (default: docs)
  --serial <id>        the device, when more than one is connected
  --status-bar <px>    height cut from the top of every capture (default: 110)
  --skip-build         install the APK that is already built
  --keep-orders        leave the demo orders on the server

The app data on the phone is wiped, and the orders this run creates on the
server are deleted at the end.
Needs adb and ffmpeg on the PATH, env.json with a valid key, and flutter.''';

const _apk = 'build/app/outputs/flutter-apk/app-release.apk';

Future<void> main(List<String> args) async {
  if (args.contains('--help') || args.contains('-h')) {
    stdout.writeln(_usage);
    return;
  }
  final options = _Options.parse(args);
  if (options == null) {
    stderr.writeln(_usage);
    exitCode = 64;
    return;
  }

  try {
    final adb = Adb(package: appPackage, serial: options.serial);
    await adb.requireDevice();
    if (options.dump) {
      for (final node in await adb.dump()) {
        if (node.label.isNotEmpty || node.isTextField) stdout.writeln(node);
      }
      return;
    }
    await _requireTool('ffmpeg');

    final dio = buildApiClient(apiKey: readApiKey());
    await _seed(dio);
    if (!options.skipBuild) await _build();
    stdout.writeln('Installing the app');
    await adb.install(_apk);

    final server = DemoServer(dio);
    final screenshots = '${options.out}/screenshots';
    Directory(screenshots).createSync(recursive: true);
    try {
      await CaptureSession(
        adb: adb,
        server: server,
        media: Media(statusBarPixels: options.statusBar),
        screenshots: screenshots,
        gif: '${options.out}/demo.gif',
      ).run();
    } finally {
      if (!options.keepOrders) await _cleanUp(server);
    }
  } on ToolFailure catch (failure) {
    stderr.writeln(failure.message);
    exitCode = 1;
  } on DioException catch (error) {
    stderr.writeln(
      'Network error (${error.type.name}): ${error.message ?? error.error}',
    );
    exitCode = 1;
  } on ProcessException catch (error) {
    stderr.writeln('Could not run ${error.executable}: ${error.message}');
    exitCode = 1;
  }
}

/// Runs while an error may be on its way out, so it must not replace it.
Future<void> _cleanUp(DemoServer server) async {
  try {
    final deleted = await server.deleteCreated();
    stdout.writeln('Deleted $deleted demo orders from the server');
  } on ToolFailure catch (failure) {
    stderr.writeln('Could not delete the demo orders: ${failure.message}');
  }
}

Future<void> _seed(Dio dio) async {
  final summary = StringBuffer();
  await Seeder(dio, out: summary).run();
  stdout.write(
    'Demo data: ${summary.toString().trimRight().split('\n').last}\n',
  );
}

Future<void> _build() async {
  stdout.writeln('Building the release APK');
  final build = await Process.start('flutter', [
    'build',
    'apk',
    '--release',
    '--dart-define-from-file=env.json',
  ], mode: ProcessStartMode.inheritStdio);
  if (await build.exitCode != 0) throw const ToolFailure('The build failed.');
}

Future<void> _requireTool(String name) async {
  try {
    await Process.run(name, ['-version']);
  } on ProcessException {
    throw ToolFailure('$name is not installed or not on the PATH.');
  }
}

class _Options {
  const _Options({
    required this.dump,
    required this.out,
    required this.serial,
    required this.statusBar,
    required this.skipBuild,
    required this.keepOrders,
  });

  static _Options? parse(List<String> args) {
    var dump = false;
    var out = 'docs';
    String? serial;
    var statusBar = 110;
    var skipBuild = false;
    var keepOrders = false;
    final rest = [...args];
    while (rest.isNotEmpty) {
      switch (rest.removeAt(0)) {
        case 'dump':
          dump = true;
        case '--out' when rest.isNotEmpty:
          out = rest.removeAt(0);
        case '--serial' when rest.isNotEmpty:
          serial = rest.removeAt(0);
        case '--status-bar' when rest.isNotEmpty:
          final pixels = int.tryParse(rest.removeAt(0));
          if (pixels == null) return null;
          statusBar = pixels;
        case '--skip-build':
          skipBuild = true;
        case '--keep-orders':
          keepOrders = true;
        default:
          return null;
      }
    }
    return _Options(
      dump: dump,
      out: out,
      serial: serial,
      statusBar: statusBar,
      skipBuild: skipBuild,
      keepOrders: keepOrders,
    );
  }

  final bool dump;
  final String out;
  final String? serial;
  final int statusBar;
  final bool skipBuild;
  final bool keepOrders;
}
