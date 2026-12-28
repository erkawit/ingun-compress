/// What only Linux needs: the AppImage, and the desktop's list of apps for each file type.
library;

import 'dart:ffi' show Abi;
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

const _id = 'com.ingun.compress';

/// The AppImage this app runs from. Null when it was installed as a package.
final String? appImage = _appImage(Platform.environment, Platform.resolvedExecutable);

/// Other AppImages pass their own variables on to the programs they start.
String? _appImage(Map<String, String> env, String program) {
  final file = env['APPIMAGE'], dir = env['APPDIR'];
  return file != null && dir != null && p.isWithin(dir, program) ? file : null;
}

final String appImageName = 'IngUn-Compress-${Abi.current() == Abi.linuxArm64 ? 'aarch64' : 'x86_64'}.AppImage';

/// Puts a new AppImage in the place of [old]. False, with the old one untouched, when that is not possible.
Future<bool> replaceAppImage(String fresh, String old) async {
  // Beside the old one, so that the last step is a single move.
  final next = File(p.join(p.dirname(old), '.${p.basename(old)}.new'));
  try {
    await File(fresh).copy(next.path);
    final r = await Process.run('chmod', ['755', next.path]);
    if (r.exitCode != 0) throw ProcessException('chmod', [next.path], '${r.stderr}', r.exitCode);
    await next.rename(old);
    return true;
  } catch (e) {
    debugPrint('Update: $e');
    try {
      await next.delete();
    } catch (_) {}
    return false;
  }
}

/// The names that systems have for each type. The first is the one asked about.
const _mime = {
  'zip': ['application/zip'],
  '7z': ['application/x-7z-compressed'],
  'rar': ['application/vnd.rar', 'application/x-rar'],
  'tar': ['application/x-tar'],
  'gz': ['application/gzip', 'application/x-compressed-tar'],
  'bz2': ['application/x-bzip', 'application/x-bzip2', 'application/x-bzip-compressed-tar', 'application/x-bzip2-compressed-tar'],
  'xz': ['application/x-xz', 'application/x-xz-compressed-tar'],
  'zst': ['application/zstd', 'application/x-zstd-compressed-tar'],
};

/// Knows and changes which app opens which type, through the tool that all desktops share.
class LinuxDefaults {
  LinuxDefaults({String? image, String? data, String? share})
      : image = image ?? appImage,
        data = data ?? _data(Platform.environment),
        share = share ?? p.join(Platform.environment['APPDIR'] ?? '/', 'usr', 'share');

  static String _data(Map<String, String> env) {
    final x = env['XDG_DATA_HOME'] ?? '';
    return x.isEmpty ? p.join(env['HOME'] ?? '/', '.local', 'share') : x;
  }

  final String? image;

  /// Where a person's own list of apps is.
  final String data;

  /// Where the AppImage has its own entry for that list.
  final String share;

  File get _entry => File(p.join(data, 'applications', '$_id.desktop'));

  /// The program in the form that the list of apps wants it.
  String get _exec => '"${image!.replaceAllMapped(RegExp(r'["`$\\]'), (m) => '\\${m[0]}').replaceAll('\\', r'\\').replaceAll('%', '%%')}"';

  Future<Map<String, String>?> read(List<String> types) async {
    try {
      // An AppImage that was moved is no longer found by its entry.
      final here = image == null || await _entry.exists() && (await _entry.readAsString()).contains('Exec=$_exec ');
      final all = await Future.wait([
        for (final x in types) Process.run('xdg-mime', ['query', 'default', _mime[x]!.first]),
      ]);
      return {
        for (final (i, x) in types.indexed)
          x: switch ('${all[i].stdout}'.trim()) { '' => 'none', '$_id.desktop' => here ? 'us' : 'none', _ => 'other' },
      };
    } on ProcessException {
      // A system without the tool.
      return null;
    }
  }

  Future<void> choose(List<String> types) async {
    if (image != null) await _register();
    await _run('xdg-mime', ['default', '$_id.desktop', for (final x in types) ..._mime[x]!]);
  }

  /// Adds the AppImage to the person's list of apps, as a package does for all.
  Future<void> _register() async {
    final entry = await File(p.join(share, 'applications', '$_id.desktop')).readAsString();
    await _entry.create(recursive: true);
    await _entry.writeAsString(entry.replaceFirst('Exec=ingun-compress ', 'Exec=$_exec '));
    for (final x in ['mime/packages/$_id.xml', 'icons/hicolor/256x256/apps/$_id.png']) {
      final to = File(p.join(data, x));
      await to.parent.create(recursive: true);
      await File(p.join(share, x)).copy(to.path);
    }
    // Desktops without these find the entry by themselves.
    for (final (tool, dir) in [('update-mime-database', 'mime'), ('update-desktop-database', 'applications')]) {
      try {
        await Process.run(tool, [p.join(data, dir)]);
      } on ProcessException catch (e) {
        debugPrint('Defaults: $e');
      }
    }
  }

  Future<void> _run(String tool, List<String> args) async {
    final r = await Process.run(tool, args);
    if (r.exitCode != 0) throw ProcessException(tool, args, '${r.stderr}', r.exitCode);
  }
}
