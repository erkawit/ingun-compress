import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'core.dart';

/// A key someone gave this person, under the name chosen here.
class Person {
  Person(this.id, this.key, this.fingerprint, this.name);
  final String id, key, fingerprint;
  final String name;
  Map<String, String> toJson() => {'id': id, 'key': key, 'fingerprint': fingerprint, 'name': name};
}

final app = AppState();

class AppState extends ChangeNotifier {
  late Directory _dir;
  String? lang;
  ThemeMode theme = ThemeMode.system;

  /// Looks for a new version once a day.
  bool autoUpdate = true;
  DateTime updateChecked = DateTime(2000);

  /// The newest version seen, so that a waiting one is shown again at the next start.
  String? updateSeen;

  /// Where the file browser was last.
  String? folder;
  final List<Person> people = [];
  Person? me;
  bool unlocked = false;
  Timer? _idle;

  bool get thai => (lang ?? PlatformDispatcher.instance.locale.languageCode) == 'th';
  String get keyFile => p.join(_dir.path, 'me.ingunkey');
  File get _file => File(p.join(_dir.path, 'ingun.json'));

  Future<void> load({Directory? dir}) async {
    _dir = dir ?? await getApplicationSupportDirectory();
    await _dir.create(recursive: true);
    people.clear();
    me = null;
    try {
      final j = jsonDecode(await _file.readAsString()) as Map<String, dynamic>;
      lang = j['lang'] as String?;
      folder = j['folder'] as String?;
      autoUpdate = j['autoUpdate'] as bool? ?? true;
      updateChecked = DateTime.tryParse(j['updateChecked'] as String? ?? '') ?? DateTime(2000);
      updateSeen = j['updateSeen'] as String?;
      theme = ThemeMode.values.asNameMap()[j['theme']] ?? ThemeMode.system;
      for (final x in j['people'] as List? ?? []) {
        // Reads the key again, so an edited file cannot pass one off under another code.
        final k = await ask('public_read', {'text': x['key']});
        people.add(Person(k['id'], k['key'], k['fingerprint'], x['name']));
      }
    } on PathNotFoundException {
      // First start.
    } catch (e) {
      debugPrint('Settings: $e');
      // Keeps what cannot be read; saving would otherwise replace it.
      try {
        await _file.copy('${_file.path}.bad');
      } catch (_) {}
    }
    await _readKey();
  }

  Future<void> _readKey() async {
    if (!File(keyFile).existsSync()) return;
    try {
      final k = await ask('key_read', {'file': keyFile});
      me = Person(k['id'], k['key'], k['fingerprint'], k['name']);
    } catch (e) {
      debugPrint('Key: $e');
    }
  }

  /// At once, so that two quick changes cannot fight over the same file.
  void save() {
    try {
      File('${_file.path}.tmp')
        ..writeAsStringSync(jsonEncode({
          'lang': lang,
          'theme': theme.name,
          'folder': folder,
          'autoUpdate': autoUpdate,
          'updateChecked': updateChecked.toIso8601String(),
          'updateSeen': updateSeen,
          'people': people,
        }), flush: true)
        ..renameSync(_file.path);
    } on FileSystemException catch (e) {
      debugPrint('Settings: $e');
    }
  }

  void set(void Function() change) {
    change();
    notifyListeners();
    save();
  }

  Person? person(String id) => people.where((x) => x.id == id).firstOrNull;

  Future<void> createKey(String name, String password) async {
    await ask('key_create', {'file': keyFile, 'name': name, 'password': password});
    await _readKey();
    _nowUnlocked();
  }

  /// Checks the password before taking over a backup.
  Future<void> restoreKey(String from, String password) async {
    await ask('key_unlock', {'file': from, 'password': password});
    await File(from).copy(keyFile);
    await _readKey();
    _nowUnlocked();
  }

  Future<void> unlock(String password) async {
    await ask('key_unlock', {'file': keyFile, 'password': password});
    _nowUnlocked();
  }

  Future<void> changePassword(String old, String next) =>
      ask('key_password', {'file': keyFile, 'old': old, 'new': next});

  void _nowUnlocked() {
    unlocked = true;
    used();
    notifyListeners();
  }

  /// Starts the quarter of an hour again.
  void used() {
    _idle?.cancel();
    if (unlocked) _idle = Timer(const Duration(minutes: 15), lock);
  }

  Future<void> lock() async {
    _idle?.cancel();
    unlocked = false;
    notifyListeners();
    await ask('key_lock_all');
  }

  String publicFile(Person x) => const JsonEncoder.withIndent('  ')
      .convert({'app': 'IngUn Compress', 'type': 'public-key', 'name': x.name, 'key': x.key});
}
