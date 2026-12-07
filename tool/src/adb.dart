import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'env.dart';
import 'ui_dump.dart';

class Adb {
  Adb({required this.package, this.serial});

  /// The app under test. Its nodes are the only ones ever read from the
  /// screen, so nothing from another app can end up in the output.
  final String package;
  final String? serial;

  static const _recordingPath = '/sdcard/capture.mp4';

  List<String> _args(List<String> args) => [
    if (serial != null) ...['-s', serial!],
    ...args,
  ];

  Future<String> run(List<String> args) async {
    final result = await Process.run('adb', _args(args));
    if (result.exitCode != 0) {
      throw ToolFailure('adb ${args.join(' ')} failed: ${result.stderr}');
    }
    return result.stdout as String;
  }

  Future<String> shell(String command) => run(['shell', command]);

  Future<void> requireDevice() async {
    final listing = await Process.run('adb', ['devices']);
    final devices = [
      for (final line in LineSplitter.split(listing.stdout as String).skip(1))
        if (line.endsWith('\tdevice')) line.split('\t').first,
    ];
    final wanted = serial;
    if (wanted != null && !devices.contains(wanted)) {
      throw ToolFailure('Device $wanted is not connected.');
    }
    if (wanted == null && devices.length != 1) {
      throw ToolFailure(
        devices.isEmpty
            ? 'No device connected.'
            : 'More than one device connected, pass --serial.',
      );
    }
  }

  Future<void> install(String apk) async {
    await run(['install', '-r', apk]);
  }

  Future<void> clearData() async {
    await shell('pm clear $package');
  }

  Future<void> launch() async {
    await shell('monkey -p $package -c android.intent.category.LAUNCHER 1');
  }

  Future<void> setNightMode({required bool on}) async {
    await shell('cmd uimode night ${on ? 'yes' : 'no'}');
  }

  Future<bool> get nightMode async =>
      (await shell('cmd uimode night')).contains('yes');

  Future<void> setAirplaneMode({required bool on}) async {
    await shell('cmd connectivity airplane-mode ${on ? 'enable' : 'disable'}');
  }

  Future<void> setAppLocale(String tag) async {
    await shell('cmd locale set-app-locales $package --locales $tag');
  }

  Future<void> tap(UiNode node) => tapAt(node.centerX, node.centerY);

  Future<void> tapAt(int x, int y) async {
    await shell('input tap $x $y');
    await _settle();
  }

  Future<void> back() async {
    await shell('input keyevent KEYCODE_BACK');
    await _settle();
  }

  Future<void> enter() async {
    await shell('input keyevent KEYCODE_ENTER');
    await _settle();
  }

  Future<void> scrollDown() async {
    final size = RegExp(r'(\d+)x(\d+)').firstMatch(await shell('wm size'))!;
    final width = int.parse(size[1]!);
    final height = int.parse(size[2]!);
    await shell(
      'input swipe ${width ~/ 2} ${height * 3 ~/ 4} '
      '${width ~/ 2} ${height ~/ 3} 400',
    );
    await _settle();
  }

  /// Plain ASCII only: `input text` cannot type anything else.
  Future<void> type(String text) async {
    if (!RegExp(r'^[A-Za-z0-9 @._-]+$').hasMatch(text)) {
      throw ToolFailure('Cannot type "$text" through adb.');
    }
    await shell("input text '${text.replaceAll(' ', '%s')}'");
    await _settle();
  }

  Future<List<UiNode>> dump() async {
    final result = await Process.run(
      'adb',
      _args(['exec-out', 'uiautomator', 'dump', '/dev/tty']),
    );
    return [
      for (final node in parseUiDump(result.stdout as String))
        if (node.package == package) node,
    ];
  }

  Future<UiNode> waitFor(
    String text, {
    bool exact = false,
    Duration timeout = const Duration(seconds: 20),
  }) => waitForNode(
    '"$text"',
    (nodes) => exact ? nodes.findExact(text) : nodes.find(text),
    timeout: timeout,
  );

  Future<UiNode> waitForNode(
    String description,
    UiNode? Function(List<UiNode> nodes) find, {
    Duration timeout = const Duration(seconds: 20),
  }) async {
    final deadline = DateTime.now().add(timeout);
    while (true) {
      final nodes = await dump();
      final node = find(nodes);
      if (node != null) return node;
      if (DateTime.now().isAfter(deadline)) {
        throw ToolFailure(
          'Timed out waiting for $description. '
          'On the screen: ${_summary(nodes)}',
        );
      }
      await Future<void>.delayed(const Duration(milliseconds: 400));
    }
  }

  Future<void> waitUntilGone(
    String text, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final deadline = DateTime.now().add(timeout);
    while (await isShowing(text)) {
      if (DateTime.now().isAfter(deadline)) {
        throw ToolFailure('"$text" never left the screen.');
      }
      await Future<void>.delayed(const Duration(milliseconds: 400));
    }
  }

  Future<bool> isShowing(String text) async =>
      (await dump()).find(text) != null;

  String _summary(List<UiNode> nodes) {
    final labels = [
      for (final node in nodes)
        if (node.label.isNotEmpty) node.label.replaceAll('\n', ' / '),
    ];
    return labels.isEmpty ? 'nothing readable' : labels.join(' | ');
  }

  Future<void> tapLabel(String text, {bool exact = false}) async =>
      tap(await waitFor(text, exact: exact));

  Future<Uint8List> screenshot() async {
    final result = await Process.run(
      'adb',
      _args(['exec-out', 'screencap', '-p']),
      stdoutEncoding: null,
    );
    if (result.exitCode != 0) {
      throw ToolFailure('screencap failed: ${result.stderr}');
    }
    return Uint8List.fromList(result.stdout as List<int>);
  }

  Future<Process> startRecording() async {
    final process = await Process.start(
      'adb',
      _args(['shell', 'screenrecord', '--bit-rate', '8000000', _recordingPath]),
    );
    unawaited(process.stdout.drain<void>());
    unawaited(process.stderr.drain<void>());
    await Future<void>.delayed(const Duration(seconds: 2));
    return process;
  }

  /// screenrecord only finalizes the file when it is interrupted, not killed.
  Future<void> stopRecording(Process recording, String savedAs) async {
    await shell('pkill -INT screenrecord');
    await recording.exitCode;
    await Future<void>.delayed(const Duration(seconds: 2));
    await run(['pull', _recordingPath, savedAs]);
    await shell('rm $_recordingPath');
  }

  Future<void> _settle() =>
      Future<void>.delayed(const Duration(milliseconds: 600));
}
