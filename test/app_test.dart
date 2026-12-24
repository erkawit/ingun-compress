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

  testWidgets('settings and people survive a restart', (w) async {
    await start(w, const Size(400, 800));
    await w.runAsync(() async {
      final k = await ask('key_create', {'file': p.join(dir.path, 'x.ingunkey'), 'name': 'x', 'password': 'password x'});
      app.people.add(Person(k['id'], k['key'], k['fingerprint'], 'เอ็กซ์'));
      app.theme = ThemeMode.dark;
      await app.save();
      app.theme = ThemeMode.light;
      await app.load(dir: Directory(p.join(dir.path, 'state')));
    });
    expect(app.theme, ThemeMode.dark);
    expect(app.people.single.name, 'เอ็กซ์');
    app.theme = ThemeMode.system;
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
        for (final icon in [Icons.unarchive_outlined, Icons.photo_size_select_large, Icons.key_outlined, Icons.settings_outlined]) {
          await tap(w, find.byIcon(icon));
        }
        await w.pumpWidget(const SizedBox());
      }
    });
  }

  test('small things', () {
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
