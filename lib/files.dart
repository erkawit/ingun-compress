import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'core.dart';
import 'text.dart';

/// Tests turn this on to use the app the way it is on Android.
bool android = Platform.isAndroid;
bool get phone => android || Platform.isIOS;
const _system = MethodChannel('ingun/system');

const archiveExt = {'ingun', 'zip', '7z', 'rar', 'tar', 'gz', 'tgz', 'bz2', 'tbz2', 'xz', 'txz', 'zst'};
const pictureExt = {'jpg', 'jpeg', 'png', 'webp', 'gif', 'bmp', 'tif', 'tiff', 'ico'};

String extOf(String path) => p.extension(path).replaceFirst('.', '').toLowerCase();

/// Files other apps or the desktop asked this app to open.
Future<List<String>> openedFiles(void Function(List<String>) later) async {
  if (!(phone || Platform.isMacOS)) return [];
  _system.setMethodCallHandler((c) async {
    if (c.method == 'opened') later((c.arguments as List).cast<String>());
  });
  try {
    return (await _system.invokeListMethod<String>('opened')) ?? [];
  } on MissingPluginException {
    return [];
  }
}

/// Whether the app may look through the folders. Only Android has to be asked.
Future<bool> mayBrowse() async => !android || (await _system.invokeMethod<bool>('mayBrowse') ?? false);

/// Leads to where the person allows it. The answer is there when the app is in front again.
Future<void> askToBrowse() => _system.invokeMethod<void>('askToBrowse');

/// The usual folders and the drives, each with its kind.
Future<List<(String, String)>> places() async {
  final l = android ? await _system.invokeListMethod<Map>('places') ?? [] : await ask('places') as List;
  return [for (final x in l) (x['kind'] as String, x['path'] as String)];
}

Future<List<String>> _pick({bool many = true, bool pictures = false}) async =>
    (await _system.invokeListMethod<String>('pick', {'many': many, 'pictures': pictures})) ?? [];

Future<List<String>> pickFiles() async => android ? _pick() : [for (final f in await openFiles()) f.path];

Future<List<String>> pickPictures() async => android
    ? _pick(pictures: true)
    : [
      for (final f in await openFiles(acceptedTypeGroups: [
        XTypeGroup(label: t('pictures'), extensions: pictureExt.toList(), mimeTypes: const ['image/*'], uniformTypeIdentifiers: const ['public.image']),
      ]))
        f.path,
    ];

/// Phones know no file type for most archives, so all files are offered.
Future<String?> pickOne() async => android ? (await _pick(many: false)).firstOrNull : (await openFile())?.path;

Future<String?> pickFolder({String? from}) => getDirectoryPath(initialDirectory: from);

/// Whether Android lets the app write into any folder by its path.
Future<bool> mayWrite() async => await _system.invokeMethod<bool>('mayWrite') ?? false;

/// Lets Android ask for a folder, which works without access to all files. The
/// address is not a path, and only [publish] can write there.
Future<({String address, String name})?> pickTree() async {
  final l = await _system.invokeListMethod<String>('pickTree') ?? [];
  return l.isEmpty ? null : (address: l[0], name: l[1]);
}

/// Shows new files in a folder of the person's to the gallery and other apps.
Future<void> announce(String path) => _system.invokeMethod<void>('announce', path);

/// A folder on Android the way people know it, without the start they never see.
String shownFolder(String path) => path.replaceFirst(RegExp(r'^/storage/emulated/\d+/(?=.)'), '');

/// Where results go when nothing else was chosen. Android gets a private
/// folder first; [publish] then copies the result to Downloads.
Future<String> outputFolder(String? beside) async {
  if (android) {
    final d = Directory(p.join((await getTemporaryDirectory()).path, 'out', '${DateTime.now().microsecondsSinceEpoch}'));
    return (await d.create(recursive: true)).path;
  }
  if (Platform.isIOS) return (await getApplicationDocumentsDirectory()).path;
  return beside == null ? (await getDownloadsDirectory() ?? await getApplicationDocumentsDirectory()).path : p.dirname(beside);
}

/// Copies a result to Downloads on Android, or [to] a folder from [pickTree]. Elsewhere it is already in place.
/// Returns where it is then, which nobody can tell for a folder from [pickTree].
Future<String?> publish(String path, {String? to}) async {
  if (!android) return path;
  final there = await _system.invokeMethod<String>('publish', {'path': path, 'to': to});
  return to == null ? there ?? path : null;
}

/// Where to find the result, in words, on phones.
String savedWhere(String path) => switch (Platform.operatingSystem) {
      'android' => t('inDownloads'),
      'ios' => t('inFiles'),
      _ => p.dirname(path),
    };

Future<void> reveal(String path) async {
  if (Platform.isWindows) {
    // Explorer wants the quotes only around the path.
    await Process.start('explorer.exe', ['/select,', path]);
  } else if (Platform.isMacOS) {
    await Process.run('open', ['-R', path]);
  } else if (Platform.isLinux) {
    await Process.run('xdg-open', [p.dirname(path)]);
  }
}

/// Whether IngUn Explorer, the file manager beside this app, is installed. There is none for Linux and iOS.
Future<bool> hasExplorer() async {
  try {
    return await _system.invokeMethod<bool>('hasExplorer') ?? false;
  } on MissingPluginException {
    return false;
  }
}

/// Shows a folder, or the folder a file is in, in IngUn Explorer. The system's own file manager steps in when that fails.
Future<void> showInExplorer(String path) async {
  final folder = await FileSystemEntity.isDirectory(path) ? path : p.dirname(path);
  try {
    await _system.invokeMethod<void>('showInExplorer', folder);
  } on PlatformException {
    // Removed a moment ago, for example.
    if (phone) rethrow;
    await reveal(path);
  }
}

/// Opens a file with whatever program it belongs to.
Future<void> openWithSystem(String path) async {
  final (tool, args) = switch (Platform.operatingSystem) {
    'windows' => ('explorer.exe', [path]),
    'macos' => ('open', [path]),
    _ => ('xdg-open', [path]),
  };
  await Process.start(tool, args, mode: ProcessStartMode.detached);
}

/// Colors the title bar to match the app instead of the system.
Future<void> paintTitleBar(String theme) async {
  if (!Platform.isWindows && !Platform.isMacOS) return;
  try {
    await _system.invokeMethod<void>('theme', theme);
  } on MissingPluginException {
    // Tests have no window.
  }
}

final bool canShare = !Platform.isLinux;

Future<void> share(List<String> paths, {String? subject, Rect? from}) =>
    SharePlus.instance.share(ShareParams(files: [for (final x in paths) XFile(x)], subject: subject, sharePositionOrigin: from));

/// Saves a small text file where the person chooses. Returns its name, or null.
Future<String?> saveText(String name, String text) async {
  if (phone) {
    final f = File(p.join(await outputFolder(null), name));
    await f.writeAsString(text);
    await publish(f.path);
    return name;
  }
  final to = await getSaveLocation(suggestedName: name);
  if (to == null) return null;
  await File(to.path).writeAsString(text);
  return p.basename(to.path);
}

/// Removes what no file system accepts.
String cleanName(String s) => s.replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1f]'), '_').trim().replaceAll(RegExp(r'^\.+|[. ]+$'), '');

String bytes(num n) {
  const u = ['B', 'KB', 'MB', 'GB', 'TB'];
  var i = 0;
  var x = n.toDouble();
  while (x >= 1000 && i < u.length - 1) {
    x /= 1024;
    i++;
  }
  return '${i == 0 || x >= 100 ? x.round() : x.toStringAsFixed(1)} ${u[i]}';
}

/// Size of files and folders, counted away from the interface.
Future<int> sizeOf(String path) async {
  if (await FileSystemEntity.isFile(path)) return File(path).length();
  var n = 0;
  try {
    await for (final e in Directory(path).list(recursive: true, followLinks: false)) {
      if (e is File) n += await e.length();
    }
  } on FileSystemException {
    // Unreadable parts are reported when compressing.
  }
  return n;
}
