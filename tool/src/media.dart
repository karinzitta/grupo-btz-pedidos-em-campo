import 'dart:io';
import 'dart:typed_data';

import 'env.dart';

/// Turns raw captures into the images the README shows: the status bar is cut
/// off, since its clock and notifications say nothing about the app.
class Media {
  const Media({required this.statusBarPixels});

  final int statusBarPixels;

  String get _crop => 'crop=iw:ih-$statusBarPixels:0:$statusBarPixels';

  Future<void> saveScreenshot(Uint8List png, String path) async {
    final raw = File('$path.raw.png')..writeAsBytesSync(png);
    try {
      await _ffmpeg(['-i', raw.path, '-vf', '$_crop,scale=iw/2:-1', path]);
    } finally {
      raw.deleteSync();
    }
  }

  /// Four times faster, 10 frames a second, one shared palette to keep the
  /// file small.
  Future<void> saveGif(String video, String path) => _ffmpeg([
    '-i',
    video,
    '-vf',
    '$_crop,setpts=PTS/4,fps=10,scale=360:-2:flags=lanczos,'
        'split[a][b];[a]palettegen=max_colors=128[p];'
        '[b][p]paletteuse=dither=bayer:bayer_scale=4',
    '-loop',
    '0',
    path,
  ]);

  Future<void> _ffmpeg(List<String> args) async {
    final result = await Process.run('ffmpeg', ['-v', 'error', '-y', ...args]);
    if (result.exitCode != 0) {
      throw ToolFailure('ffmpeg failed: ${result.stderr}');
    }
  }
}
