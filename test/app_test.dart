// Uses the real app with the real core, the way a person would.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ingun_compress/core.dart';
import 'package:ingun_compress/files.dart';
import 'package:ingun_compress/main.dart';
import 'package:ingun_compress/state.dart';
import 'package:ingun_compress/text.dart';
import 'package:ingun_compress/ui/parts.dart';
import 'package:ingun_compress/ui/table.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

late Directory dir;

/// Lets real work happen until [done] or a minute has passed.
Future<void> until(WidgetTester w, bool Function() done, String what) async {
  for (var i = 0; i < 600; i++) {
    await w.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await w.pump(const Duration(milliseconds: 100));
    if (done()) {
      // Dialogs and messages finish moving.
      await w.pump(const Duration(milliseconds: 400));
      return;
    }
  }
  fail('Waited in vain for $what. On screen: ${find.byType(Text).evaluate().map((e) => (e.widget as Text).data).toList()}');
}

bool sees(String s) => find.textContaining(s).evaluate().isNotEmpty;

Future<void> tap(WidgetTester w, Finder f) async {
  await w.ensureVisible(f.last);
  await w.pump(const Duration(milliseconds: 50));
  await w.tap(f.last);
  await w.pump(const Duration(milliseconds: 400));
}

Future<void> start(WidgetTester w, Size size, {List<String> files = const [], bool fresh = true}) async {
  w.view.physicalSize = size;
  w.view.devicePixelRatio = 1;
  addTearDown(w.view.reset);
  if (fresh) await w.runAsync(() => app.load(dir: Directory(p.join(dir.path, 'state'))));
  app.lang = 'th';
  await w.pumpWidget(IngUnApp(key: UniqueKey(), files: files));
  await w.pump(const Duration(milliseconds: 100));
}

void main() {
  setUp(() => dir = Directory.systemTemp.createTempSync('ingun'));
  tearDown(() async {
    await app.lock();
    dir.deleteSync(recursive: true);
  });
  setUpAll(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(SystemChannels.platform, (c) async => null));

  File make(String name, [String? text]) => File(p.join(dir.path, name))..writeAsStringSync(text ?? 'สวัสดี ' * 20000);

  testWidgets('a password file there and back', (w) async {
    final f = make('รายงาน.txt');
    await start(w, const Size(1100, 1200), files: [f.path]);
    await until(w, () => sees('รายงาน.txt'), 'the file');
    await tap(w, find.text(t('lockPassword')));
    await tap(w, find.text(t('doLock')));
    expect(sees(t('short', [minPassword])), isTrue);
    final fields = find.byType(PasswordField);
    await w.enterText(fields.at(0), 'ลับมาก 2026!');
    await w.enterText(fields.at(1), 'ลับมาก 2027!');
    await tap(w, find.text(t('doLock')));
    expect(sees(t('mismatch')), isTrue);
    await w.enterText(fields.at(1), 'ลับมาก 2026!');
    await tap(w, find.text(t('doLock')));
    await until(w, () => sees(t('done')), 'the archive');
    final out = File(p.join(dir.path, 'รายงาน.ingun'));
    expect(out.existsSync(), isTrue);
    expect(f.existsSync(), isTrue);

    await w.pumpWidget(const SizedBox());
    await start(w, const Size(1100, 1200), files: [out.path]);
    await until(w, () => sees(t('lockedPassword')), 'the lock');
    await w.enterText(find.byType(PasswordField), 'wrong');
    await tap(w, find.text(t('extract')));
    await until(w, () => sees(t('e_wrong_password')), 'the refusal');
    await w.enterText(find.byType(PasswordField), 'ลับมาก 2026!');
    await tap(w, find.text(t('extract')));
    await until(w, () => sees(t('done')), 'the files');
    expect(File(p.join(dir.path, 'รายงาน (2).txt')).readAsStringSync(), f.readAsStringSync());
  });

  testWidgets('make a key, add a person, send, and open what they sent', (w) async {
    // The other person
    final theirs = p.join(dir.path, 'malee.ingunkey');
    final k = await w.runAsync(() => ask('key_create', {'file': theirs, 'name': 'มาลี', 'password': 'malee password'})) as Map;
    final pub = make('malee.ingunpub', jsonEncode({'name': 'มาลี', 'key': k['key']}));
    await start(w, const Size(1100, 1400));
    await tap(w, find.text(t('keys')));
    await tap(w, find.text(t('createKey')));
    await w.enterText(find.widgetWithText(TextField, t('yourName')), 'สมชาย');
    final fields = find.byType(PasswordField);
    await w.enterText(fields.at(0), 'my own password');
    await w.enterText(fields.at(1), 'my own password');
    await tap(w, find.text(t('create')));
    await until(w, () => sees(t('checkCode')), 'my key');
    expect(app.me!.name, 'สมชาย');
    expect(File(app.keyFile).readAsStringSync(), isNot(contains('AGE-SECRET')));

    await w.pumpWidget(const SizedBox());
    await start(w, const Size(1100, 1400), files: [pub.path], fresh: false);
    await until(w, () => sees(t('compareCode')), 'the new person');
    expect(sees(k['fingerprint'] as String), isTrue);
    await tap(w, find.text(t('add')));
    await until(w, () => app.people.isNotEmpty, 'the list');

    await w.pumpWidget(const SizedBox());
    await w.runAsync(app.lock);
    final f = make('ลับ.txt');
    await start(w, const Size(1100, 1400), files: [f.path], fresh: false);
    await until(w, () => sees('ลับ.txt'), 'the file');
    await tap(w, find.text(t('lockPerson')));
    await tap(w, find.byType(DropdownButtonFormField<String>));
    await tap(w, find.text('มาลี'));
    await tap(w, find.text(t('doLock')));
    await until(w, () => sees(t('unlockTitle')), 'the key password');
    await w.enterText(find.byType(PasswordField), 'my own password');
    await tap(w, find.text(t('unlock')));
    await until(w, () => sees(t('done')), 'the archive');

    // Malee opens it and answers with a file of her own.
    await w.runAsync(() async {
      await app.lock();
      await ask('key_unlock', {'file': theirs, 'password': 'malee password'});
      final r = await Job().run('unpack', {'path': p.join(dir.path, 'ลับ.ingun'), 'dest': p.join(dir.path, 'malee'), 'password': null});
      expect(r['from']['id'], app.me!.id);
      await Job().run('pack', {
        'inputs': [make('ตอบ.txt').path],
        'output': p.join(dir.path, 'answer.ingun'),
        'format': 'ingun',
        'level': 'fast',
        'lock': {
          'person': {'to': app.me!.key, 'me': k['id']}
        },
      });
      await app.lock();
      await app.unlock('my own password');
    });
    await w.pumpWidget(const SizedBox());
    await start(w, const Size(1100, 1400), files: [p.join(dir.path, 'answer.ingun')], fresh: false);
    await until(w, () => sees(t('lockedKey')), 'the lock');
    await tap(w, find.text(t('extract')));
    await until(w, () => sees(t('fromKnown', ['มาลี'])), 'the sender');

    // Without her in the list, the same file must not look trusted.
    app.people.clear();
    await w.pumpWidget(const SizedBox());
    await start(w, const Size(1100, 1400), files: [p.join(dir.path, 'answer.ingun')], fresh: false);
    await until(w, () => sees(t('lockedKey')), 'the lock');
    await tap(w, find.text(t('extract')));
    await until(w, () => sees(t('fromUnknown')), 'the warning');
    expect(sees('มาลี'), isFalse);
    await w.runAsync(app.lock);
  });

  testWidgets('language and colors change at once', (w) async {
    await start(w, const Size(1300, 800));
    await tap(w, find.byIcon(Icons.settings_outlined));
    T chosen<T>() => w.widget<Choice<T>>(find.byType(Choice<T>)).value;
    for (final (mode, word) in [(ThemeMode.dark, 'themeDark'), (ThemeMode.light, 'themeLight'), (ThemeMode.system, 'themeSystem'), (ThemeMode.dark, 'themeDark')]) {
      await tap(w, find.text(t(word)));
      await w.pump(const Duration(milliseconds: 400));
      expect(chosen<ThemeMode>(), mode);
      if (mode != ThemeMode.system) {
        expect(Theme.of(w.element(find.byType(Choice<ThemeMode>))).brightness, mode == ThemeMode.dark ? Brightness.dark : Brightness.light);
      }
    }
    for (final (lang, title) in [('English', 'Settings'), ('ไทย', 'ตั้งค่า'), ('English', 'Settings')]) {
      await tap(w, find.text(lang));
      expect(find.text(title), findsNWidgets(2), reason: 'the menu and the heading');
    }
    // Pages that were built before the change must follow too.
    for (final (icon, title) in [
      (Icons.compress, 'Compress files'),
      (Icons.unarchive_outlined, 'Open an archive'),
      (Icons.photo_size_select_large, 'Make pictures smaller'),
      (Icons.key_outlined, 'Keys and people'),
    ]) {
      await tap(w, find.descendant(of: find.byType(NavigationRail), matching: find.byIcon(icon)));
      expect(find.text(title), findsOneWidget);
    }
    await tap(w, find.byIcon(Icons.folder_copy_outlined));
    expect(sees('Search this folder'), isTrue);
    app.theme = ThemeMode.system;
  });

  testWidgets('look through folders, compress from there, and take one file out', (w) async {
    for (final n in ['10. สิบ.txt', '9. เก้า.txt']) {
      make(n);
    }
    Directory(p.join(dir.path, 'งาน', 'ย่อย')).createSync(recursive: true);
    make('งาน/ใน.txt', 'ข้างใน');
    make('งาน/ย่อย/ลึก.txt', 'ลึก');
    await w.runAsync(() => app.load(dir: Directory(p.join(dir.path, 'state'))));
    app.folder = dir.path;
    await start(w, const Size(1300, 800), fresh: false);
    await until(w, () => sees('9. เก้า.txt'), 'the folder');
    double y(String s) => w.getTopLeft(find.text(s)).dy;
    expect(y('งาน') < y('9. เก้า.txt') && y('9. เก้า.txt') < y('10. สิบ.txt'), isTrue);

    // Into a folder and back up
    Future<void> twice(String s) async {
      await w.tap(find.text(s));
      await w.pump(const Duration(milliseconds: 50));
      await w.tap(find.text(s));
      await w.pump(const Duration(milliseconds: 50));
    }

    await twice('งาน');
    await until(w, () => sees('ใน.txt'), 'the inner folder');
    await w.sendKeyEvent(LogicalKeyboardKey.backspace);
    await until(w, () => sees('9. เก้า.txt'), 'the outer folder');

    await tap(w, find.text('งาน'));
    await tap(w, find.widgetWithText(FilledButton, t('doCompress')));
    await until(w, () => sees(t('compressTitle')), 'the page');
    await until(w, () => find.widgetWithText(FilledButton, t('doCompress')).evaluate().isNotEmpty, 'the button');
    await tap(w, find.widgetWithText(FilledButton, t('doCompress')));
    await until(w, () => sees(t('done')), 'the archive');

    // The new file is there on return, and opens by a double click.
    await tap(w, find.byIcon(Icons.folder_copy_outlined));
    await until(w, () => sees('งาน.zip'), 'the archive in the list');
    await twice('งาน.zip');
    await until(w, () => sees(t('extractAll')), 'the archive');
    await twice('งาน');
    await until(w, () => sees('ใน.txt'), 'its contents');
    await tap(w, find.text('ใน.txt'));
    await tap(w, find.text(t('extractChosen', [1])));
    await until(w, () => sees(t('done')), 'the file');
    final out = Directory(dir.path).listSync(recursive: true).whereType<File>().where((f) => p.basename(f.path) == 'ใน.txt');
    expect(out.length, 2);
    expect(Directory(dir.path).listSync(recursive: true).where((f) => p.basename(f.path) == 'ลึก.txt').length, 1);
  });

  testWidgets('settings and people survive a restart', (w) async {
    await start(w, const Size(400, 800));
    await w.runAsync(() async {
      final k = await ask('key_create', {'file': p.join(dir.path, 'x.ingunkey'), 'name': 'x', 'password': 'password x'});
      app.people.add(Person(k['id'], k['key'], k['fingerprint'], 'เอ็กซ์'));
      app.theme = ThemeMode.dark;
      app.save();
      app.theme = ThemeMode.light;
      await app.load(dir: Directory(p.join(dir.path, 'state')));
    });
    expect(app.theme, ThemeMode.dark);
    expect(app.people.single.name, 'เอ็กซ์');
    app.theme = ThemeMode.system;
  });

  testWidgets('results open in IngUn Explorer where it is installed', (w) async {
    const c = MethodChannel('ingun/system');
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final shown = <String>[];
    var installed = true;
    m.setMockMethodCallHandler(c, (call) async {
      if (call.method == 'hasExplorer') return installed;
      if (call.method == 'showInExplorer') shown.add(call.arguments as String);
      return null;
    });
    addTearDown(() {
      m.setMockMethodCallHandler(c, null);
      // The next test starts where nobody has been.
      app.folder = null;
    });
    final a = make('ก ข.txt');
    Future<void> pack() async {
      await start(w, const Size(1300, 800), files: [a.path]);
      await until(w, () => find.widgetWithText(FilledButton, t('doCompress')).evaluate().isNotEmpty, 'the button');
      await tap(w, find.widgetWithText(FilledButton, t('doCompress')));
      await until(w, () => sees(t('done')), 'the archive');
    }

    // A file leads to its folder.
    await pack();
    await until(w, () => sees(t('showInExplorer')), 'the way there');
    expect(sees(t('showInFolder')), isFalse);
    await tap(w, find.text(t('showInExplorer')));
    await until(w, () => shown.isNotEmpty, 'the other app');
    expect(shown, [dir.path]);
    // A folder opens itself.
    final sub = Directory(p.join(dir.path, 'ก'))..createSync();
    await w.runAsync(() => showInExplorer(sub.path));
    expect(shown.last, sub.path);
    await w.pumpWidget(const SizedBox());

    installed = false;
    await pack();
    await until(w, () => sees(t('showInFolder')), 'the usual way');
    expect(sees(t('showInExplorer')), isFalse);
  });

  final published = <Map<String, String?>>[];

  /// Answers for Android: [allowed] says whether the files may be listed.
  void beAndroid(WidgetTester w, bool Function() allowed, {VoidCallback? onAsk}) {
    android = true;
    const c = MethodChannel('ingun/system');
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(c, (call) async => switch (call.method) {
          'opened' => <String>[],
          'hasExplorer' => true,
          'mayBrowse' || 'mayWrite' => allowed(),
          'pickTree' => ['content://cards/tree/box', 'กล่อง'],
          'publish' => published.add((call.arguments as Map).cast()),
          'askToBrowse' => onAsk?.call(),
          'places' => [
              {'kind': 'storage', 'path': dir.path},
            ],
          _ => null,
        });
    addTearDown(() {
      android = false;
      m.setMockMethodCallHandler(c, null);
    });
  }

  testWidgets('Android lists the files at once, and a tap opens them', (w) async {
    var allowed = false, asked = false;
    beAndroid(w, () => allowed, onAsk: () => asked = true);
    make('รายงาน.txt');
    Directory(p.join(dir.path, 'งาน')).createSync();
    make('งาน/ใน.txt');
    await start(w, const Size(360, 760));
    await until(w, () => sees(t('browseAllow')), 'the question');
    await tap(w, find.text(t('browseAllow')));
    expect(asked, isTrue);

    // Back from the settings
    allowed = true;
    w.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    w.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await until(w, () => sees('รายงาน.txt'), 'the files');
    expect(sees(t('browseAllow')), isFalse);

    // One tap goes in, the back button goes out.
    await tap(w, find.text('งาน'));
    await until(w, () => sees('ใน.txt'), 'the inner folder');
    await w.binding.handlePopRoute();
    await until(w, () => sees('รายงาน.txt'), 'the outer folder');

    // Holding a folder chooses it instead, and then taps choose more.
    await w.longPress(find.text('งาน'));
    await w.pump(const Duration(milliseconds: 400));
    await tap(w, find.text('รายงาน.txt'));
    expect(sees(t('isChosen', [1, 1, '']).trim()), isTrue);
    await w.binding.handlePopRoute();
    await w.pump(const Duration(milliseconds: 400));
    expect(find.widgetWithText(FilledButton, t('doCompress')), findsNothing);
    await tap(w, find.text('รายงาน.txt'));
    await tap(w, find.widgetWithText(FilledButton, t('doCompress')));
    await until(w, () => sees(t('compressTitle')) && sees('รายงาน.txt'), 'the page');

    // The next start shows them without a question.
    await w.pumpWidget(const SizedBox());
    await start(w, const Size(360, 760), fresh: false);
    await until(w, () => sees('รายงาน.txt'), 'the files again');
  });

  testWidgets('Android takes files out into a folder of choice', (w) async {
    var allowed = true;
    beAndroid(w, () => allowed);
    published.clear();
    final f = make('ใน.txt');
    final zip = p.join(dir.path, 'ชุด.zip');
    await w.runAsync(() => Job().run('pack', {'inputs': [f.path], 'output': zip, 'format': 'zip', 'level': 'fast', 'lock': 'none'}));
    Directory(p.join(dir.path, 'งาน')).createSync();
    for (final scale in [1.0, 1.5]) {
      await w.pumpWidget(const SizedBox());
      await start(w, const Size(420, 600), files: [zip]);
      w.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(w.platformDispatcher.clearAllTestValues);
      await until(w, () => sees(t('extractAll')), 'the archive');
      expect(sees('Download/IngUn Compress'), isTrue);
      await tap(w, find.text(t('chooseFolder')));
      await until(w, () => find.widgetWithText(ListTile, 'งาน').evaluate().isNotEmpty, 'the folders beside the archive');
      expect(find.widgetWithText(ListTile, 'ใน.txt'), findsNothing);
      await tap(w, find.widgetWithText(ListTile, 'งาน'));
      await until(w, () => sees(scale == 1 ? t('noFolders') : 'ใหม่'), 'the inner folder');
      await tap(w, find.byIcon(Icons.create_new_folder_outlined));
      await w.enterText(find.widgetWithText(TextField, t('folderName')), 'ใหม่');
      await tap(w, find.text(t('create')));
      await until(w, () => sees(p.join('งาน', 'ใหม่')), 'the new folder');
      await tap(w, find.text(t('useFolder')));
      await until(w, () => sees(t('extractAll')), 'the page');
      await tap(w, find.text(t('extractAll')));
      await until(w, () => sees(t('done')), 'the file');
      expect(sees(t('savedIn', [p.join(dir.path, 'งาน', 'ใหม่')])), isTrue);
      await until(w, () => sees(t('showInExplorer')), 'the way there');
    }
    expect(File(p.join(dir.path, 'งาน', 'ใหม่', 'ใน.txt')).readAsStringSync(), f.readAsStringSync());
    expect(published, isEmpty);
  });

  testWidgets('Android asks the system for a folder without access to all files', (w) async {
    beAndroid(w, () => false);
    published.clear();
    final f = make('ใน.txt');
    final zip = p.join(dir.path, 'ชุด.zip');
    await w.runAsync(() => Job().run('pack', {'inputs': [f.path], 'output': zip, 'format': 'zip', 'level': 'fast', 'lock': 'none'}));
    const paths = MethodChannel('plugins.flutter.io/path_provider');
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(paths, (_) async => dir.path);
    addTearDown(() => m.setMockMethodCallHandler(paths, null));
    await start(w, const Size(420, 800), files: [zip]);
    await until(w, () => sees(t('extractAll')), 'the archive');
    await tap(w, find.text(t('chooseFolder')));
    await until(w, () => sees('กล่อง'), 'the folder');
    await tap(w, find.text(t('extractAll')));
    await until(w, () => sees(t('done')), 'the file');
    expect(published.single['to'], 'content://cards/tree/box');
    expect(sees(t('savedIn', ['กล่อง'])), isTrue);
    // Only the private copy has a path, and nobody should be led there.
    await w.pump(const Duration(milliseconds: 400));
    expect(sees(t('showInExplorer')), isFalse);
  });

  testWidgets('a computer takes files out into a folder of choice', (w) async {
    final f = make('ใน.txt');
    final zip = p.join(dir.path, 'ชุด.zip');
    await w.runAsync(() => Job().run('pack', {'inputs': [f.path], 'output': zip, 'format': 'zip', 'level': 'fast', 'lock': 'none'}));
    await start(w, const Size(1100, 800), files: [zip]);
    await until(w, () => sees(t('extractAll')), 'the archive');
    expect(find.widgetWithText(OutlinedButton, t('chooseFolder')), findsOneWidget);
    // The system's own window answers with this.
    w.widget<SaveTo>(find.byType(SaveTo)).onChanged(p.join(dir.path, 'ที่อื่น'));
    await w.pump();
    await tap(w, find.text(t('extractAll')));
    await until(w, () => sees(t('done')), 'the file');
    expect(File(p.join(dir.path, 'ที่อื่น', 'ใน.txt')).existsSync(), isTrue);
  });

  testWidgets('the Android file list fits a small phone with large text', (w) async {
    var allowed = false;
    beAndroid(w, () => allowed);
    for (var i = 0; i < 20; i++) {
      make('${'รูปชื่อยาวมาก ' * 5}$i.jpg');
    }
    for (final lang in ['th', 'en']) {
      for (final may in [false, true]) {
        allowed = may;
        await start(w, const Size(340, 600));
        app.set(() => app.lang = lang);
        w.platformDispatcher.textScaleFactorTestValue = 1.5;
        addTearDown(w.platformDispatcher.clearAllTestValues);
        await until(w, () => may ? sees('รูปชื่อ') : sees(t('browseAllow')), 'the page');
        if (may) await tap(w, find.textContaining('รูปชื่อ').first);
        await w.pumpWidget(const SizedBox());
      }
    }
  });

  for (final (name, size) in [('a small phone', const Size(340, 600)), ('a tablet', const Size(800, 1000)), ('a desktop', const Size(1400, 800))]) {
    testWidgets('every page fits $name, also with large text', (w) async {
      final f = make('${'ไฟล์ชื่อยาวมาก ' * 5}.txt');
      for (final lang in ['th', 'en']) {
        await start(w, size, files: [f.path]);
        app.lang = lang;
        w.platformDispatcher.textScaleFactorTestValue = 1.5;
        addTearDown(w.platformDispatcher.clearAllTestValues);
        await until(w, () => sees('ไฟล์ชื่อยาว'), 'the file');
        for (final l in ['lockPassword', 'lockPerson', 'lockNone']) {
          await tap(w, find.text(t(l)));
        }
        for (final icon in [Icons.folder_copy_outlined, Icons.unarchive_outlined, Icons.photo_size_select_large, Icons.key_outlined, Icons.settings_outlined]) {
          await tap(w, find.byIcon(icon));
        }
        await w.pumpWidget(const SizedBox());
      }
    });
  }

  test('small things', () {
    expect((['10', '9', 'b2', 'B1', 'ข', 'ก']..sort(compareNames)), ['9', '10', 'B1', 'b2', 'ก', 'ข']);
    expect(strength('password1234'), lessThan(40));
    expect(strength('aaaaaaaaaaaaaaaa'), lessThan(40));
    expect(strength(makePassword()), greaterThan(65));
    expect(makePassword(), isNot(makePassword()));
    expect(cleanName('a/b:c*. '), 'a_b_c_');
    expect(cleanName('..'), '');
    expect(bytes(999), '999 B');
    expect(bytes(1536 * 1024), '1.5 MB');
    for (final e in texts.entries) {
      expect(e.value.length, 2, reason: e.key);
      expect(RegExp(r'\{\d\}').allMatches(e.value[0]).length, RegExp(r'\{\d\}').allMatches(e.value[1]).length, reason: e.key);
    }
  });
}
