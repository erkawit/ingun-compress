/// Finds, fetches and installs new versions of the app.
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'core.dart';
import 'files.dart';
import 'linux.dart';
import 'state.dart';

/// The same as in pubspec.yaml; a test compares them.
const version = '1.3.0';
const website = 'https://ingun-compress.vercel.app/#download';

enum UpdateState { idle, checking, latest, available, downloading, installing }

/// True when [a] is a later version than [b].
bool newer(String a, String b) {
  List<int> parts(String s) => [for (final x in s.split('.')) int.tryParse(x) ?? 0];
  final x = parts(a), y = parts(b);
  for (var i = 0; i < x.length || i < y.length; i++) {
    final d = (i < x.length ? x[i] : 0) - (i < y.length ? y[i] : 0);
    if (d != 0) return d > 0;
  }
  return false;
}

final updater = Updater();

class Updater extends ChangeNotifier {
  Updater({
    this.releases = 'https://github.com/erkawit/ingun-compress/releases',
    this.read = _read,
    this.install = installUpdate,
    this.current = version,
    this.temporary = getTemporaryDirectory,
    String? file,
  }) : file = file ?? _file;

  final String releases, current;

  /// Checks the signature of the list of files and returns the list.
  final Future<dynamic> Function(String text, String signature) read;
  final Future<void> Function(String path) install;
  final Future<Directory> Function() temporary;

  /// What this device installs, or null where the person has to do it.
  final String? file;

  UpdateState state = UpdateState.idle;
  String? latest;
  double? part;
  Map<String, dynamic> _files = {};
  HttpClient? _client;
  bool _cancelled = false;

  static Future<dynamic> _read(String text, String signature) => ask('update_read', {'text': text, 'signature': signature});

  static String? get _file => switch (Platform.operatingSystem) {
        'android' => 'IngUn-Compress.apk',
        'macos' => 'IngUn-Compress.dmg',
        // The portable copy has no uninstaller, and nothing to install over.
        'windows' when File(p.join(p.dirname(Platform.resolvedExecutable), 'unins000.exe')).existsSync() => 'IngUn-Compress-Setup.exe',
        'linux' when appImage != null => appImageName,
        _ => null,
      };

  /// The App Store updates iOS apps.
  static final bool offered = !Platform.isIOS;

  bool get busy => state == UpdateState.checking || state == UpdateState.downloading || state == UpdateState.installing;

  void _to(UpdateState s) {
    state = s;
    notifyListeners();
  }

  /// Once a day, without a word when it fails.
  Future<void> checkNow() async {
    if (!offered || !app.autoUpdate) return;
    final ago = DateTime.now().difference(app.updateChecked);
    if (!ago.isNegative && ago < const Duration(days: 1) && !newer(app.updateSeen ?? '', current)) return;
    try {
      await check();
    } catch (e) {
      debugPrint('Update: $e');
    }
  }

  Future<void> check() async {
    if (busy) return;
    _to(UpdateState.checking);
    try {
      final list = await _text('$releases/latest/download/update.json');
      final signature = await _text('$releases/latest/download/update.json.sig');
      final r = await read(list, signature) as Map<String, dynamic>;
      latest = r['version'] as String;
      _files = r['files'] as Map<String, dynamic>;
      app.updateSeen = latest;
      app.updateChecked = DateTime.now();
      app.save();
      _to(newer(latest!, current) ? UpdateState.available : UpdateState.latest);
    } catch (e) {
      _to(UpdateState.idle);
      rethrow;
    } finally {
      _close();
    }
  }

  /// Downloads the new version, checks it, and hands it to the system.
  Future<void> run() async {
    final name = file;
    if (state != UpdateState.available || name == null) return;
    final entry = _files[name] as Map<String, dynamic>?;
    if (entry == null) throw CoreError('bad_update', 'no $name');
    _cancelled = false;
    part = 0;
    _to(UpdateState.downloading);
    try {
      final dir = Directory(p.join((await temporary()).path, 'ingun-update'));
      if (await dir.exists()) await dir.delete(recursive: true);
      await dir.create(recursive: true);
      final to = p.join(dir.path, name);
      await _download('$releases/download/v$latest/$name', File(to), entry['size'] as int);
      await ask('update_file', {'path': to, 'sha256': entry['sha256']});
      if (_cancelled) return;
      // Installing closes the app, which would cut a task short.
      if (Job.running > 0) throw CoreError('busy', '');
      _to(UpdateState.installing);
      await install(to);
    } catch (e) {
      if (!_cancelled) rethrow;
    } finally {
      _close();
      part = null;
      _to(UpdateState.available);
    }
  }

  void cancel() {
    if (state != UpdateState.downloading) return;
    _cancelled = true;
    _close();
  }

  void _close() {
    _client?.close(force: true);
    _client = null;
  }

  Future<HttpClientResponse> _get(String url) async {
    final c = _client ??= HttpClient()
      ..connectionTimeout = const Duration(seconds: 20)
      ..userAgent = 'IngUn-Compress';
    try {
      final r = await (await c.getUrl(Uri.parse(url))).close().timeout(const Duration(seconds: 30));
      if (r.statusCode != 200) throw CoreError('network', '${r.statusCode} $url');
      return r;
    } on CoreError {
      rethrow;
    } catch (e) {
      throw CoreError('network', '$e');
    }
  }

  /// A small file; anything large is not what was asked for.
  Future<String> _text(String url) async {
    final all = <int>[];
    try {
      await for (final x in (await _get(url)).timeout(const Duration(seconds: 30))) {
        all.addAll(x);
        if (all.length > 100000) throw CoreError('bad_update', 'too long');
      }
    } on CoreError {
      rethrow;
    } catch (e) {
      throw CoreError('network', '$e');
    }
    return String.fromCharCodes(all);
  }

  Future<void> _download(String url, File to, int size) async {
    final r = await _get(url);
    final out = await to.open(mode: FileMode.write);
    var n = 0;
    try {
      await for (final x in r.timeout(const Duration(seconds: 60))) {
        n += x.length;
        if (n > size) throw CoreError('bad_update', 'too long');
        await out.writeFrom(x);
        final now = n / size;
        if ((now * 100).floor() != ((part ?? 0) * 100).floor()) {
          part = now;
          notifyListeners();
        }
      }
    } on CoreError {
      rethrow;
    } on FileSystemException {
      rethrow;
    } catch (e) {
      throw CoreError('network', '$e');
    } finally {
      await out.close();
    }
  }
}

/// Hands a checked download to the system. On computers the app closes and the new one starts.
Future<void> installUpdate(String path) async {
  if (Platform.isAndroid) {
    await const MethodChannel('ingun/system').invokeMethod<void>('install', {'path': path});
  } else if (Platform.isWindows) {
    await Process.start(path, ['/SILENT', '/SUPPRESSMSGBOXES', '/NORESTART', '/CLOSEAPPLICATIONS', '/UPDATE=1'], mode: ProcessStartMode.detached);
    exit(0);
  } else if (Platform.isMacOS) {
    final bundle = p.dirname(p.dirname(p.dirname(Platform.resolvedExecutable)));
    if (!await replaceMacApp(path, bundle)) {
      // No permission to change the app: the person drags it over, as the first time.
      await openWithSystem(path);
      return;
    }
    // Waits for this copy to end, so that only the new one runs.
    await Process.start('/bin/sh', ['-c', r'while kill -0 "$0" 2>/dev/null; do sleep 0.2; done; open "$1"', '$pid', bundle],
        mode: ProcessStartMode.detached);
    exit(0);
  } else if (Platform.isLinux) {
    // Where the person may not change the file, they fetch it as the first time.
    if (!await replaceAppImage(path, appImage!)) return openWithSystem(website);
    await Process.start(appImage!, [], mode: ProcessStartMode.detached);
    exit(0);
  }
}

/// Puts the app from a disk image in the place of [bundle]. False, with the old app untouched, when that is not possible.
Future<bool> replaceMacApp(String image, String bundle) async {
  // macOS runs a freshly downloaded app from a hidden read-only copy.
  if (!bundle.endsWith('.app') || bundle.contains('/AppTranslocation/') || bundle.startsWith('/Volumes/')) return false;
  final mount = Directory(p.join(p.dirname(image), 'image'));
  final folder = p.dirname(bundle), name = p.basenameWithoutExtension(bundle);
  final fresh = Directory(p.join(folder, '.$name-new.app')), old = Directory(p.join(folder, '.$name-old.app'));
  Future<void> run(String tool, List<String> args) async {
    final r = await Process.run(tool, args);
    if (r.exitCode != 0) throw ProcessException(tool, args, '${r.stderr}', r.exitCode);
  }

  Future<void> remove(Directory d) async {
    if (await d.exists()) await d.delete(recursive: true);
  }

  try {
    await mount.create();
    await run('/usr/bin/hdiutil', ['attach', '-nobrowse', '-readonly', '-noautoopen', '-mountpoint', mount.path, image]);
    try {
      await remove(fresh);
      await remove(old);
      await run('/usr/bin/ditto', [p.join(mount.path, 'IngUn Compress.app'), fresh.path]);
    } finally {
      await Process.run('/usr/bin/hdiutil', ['detach', '-force', mount.path]);
    }
    await run('/usr/bin/codesign', ['--verify', '--deep', '--strict', fresh.path]);
    await Directory(bundle).rename(old.path);
    try {
      await fresh.rename(bundle);
    } catch (_) {
      await old.rename(bundle);
      rethrow;
    }
  } catch (e) {
    debugPrint('Update: $e');
    try {
      await remove(fresh);
    } catch (_) {}
    return false;
  }
  try {
    await remove(old);
  } catch (e) {
    debugPrint('Update: $e');
  }
  return true;
}
