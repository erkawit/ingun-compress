// Finding, fetching and refusing new versions, from a server on this machine.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ingun_compress/core.dart';
import 'package:ingun_compress/linux.dart';
import 'package:ingun_compress/main.dart';
import 'package:ingun_compress/state.dart';
import 'package:ingun_compress/text.dart';
import 'package:ingun_compress/update.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late HttpServer server;
  late List<String> asked, installed;
  // The hash of "abc".
  var hash = '';
  const right = 'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad';

  setUp(() async {
    HttpOverrides.global = null;
    dir = Directory.systemTemp.createTempSync('ingun');
    await app.load(dir: Directory(p.join(dir.path, 'state')));
    app
      ..autoUpdate = true
      ..updateChecked = DateTime(2000)
      ..updateSeen = null;
    asked = [];
    installed = [];
    hash = right;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((r) {
      asked.add(r.uri.path);
      final body = switch (r.uri.path) {
        '/latest/download/update.json' => jsonEncode({
            'version': '9.10.0',
            'files': {
              'a.bin': {'size': 3, 'sha256': hash},
            },
          }),
        '/latest/download/update.json.sig' => 'sig',
        '/download/v9.10.0/a.bin' => 'abc',
        _ => null,
      };
      if (body == null) r.response.statusCode = 404;
      r.response.write(body ?? '');
      r.response.close();
    });
  });
  tearDown(() async {
    await server.close(force: true);
    dir.deleteSync(recursive: true);
  });

  Updater make({String current = '9.9.9', Future<dynamic> Function(String, String)? read, String path = ''}) => Updater(
        releases: 'http://127.0.0.1:${server.port}$path',
        read: read ?? (text, sig) async => jsonDecode(text),
        install: (f) async => installed.add(File(f).readAsStringSync()),
        current: current,
        file: 'a.bin',
        temporary: () async => dir,
      );

  Matcher fails(String code) => throwsA(isA<CoreError>().having((e) => e.code, 'code', code));

  test('versions are compared by number', () {
    expect(newer('1.10.0', '1.9.0'), isTrue);
    expect(newer('1.2.0', '1.2.0'), isFalse);
    expect(newer('1.2', '1.2.0'), isFalse);
    expect(newer('1.1.9', '1.2.0'), isFalse);
    expect(newer('2.0', '1.9.9'), isTrue);
  });

  test('every part names the same version', () {
    String find(String file, String pattern) => RegExp(pattern, multiLine: true).firstMatch(File(file).readAsStringSync())!.group(1)!;
    expect(find('pubspec.yaml', r'^version: ([\d.]+)'), version);
    expect(find('core/Cargo.toml', r'^version = "([\d.]+)"'), version);
    expect(find('installer/ingun.iss', r'#define AppVersion "([\d.]+)"'), version);
  });

  test('a new version is found, fetched, checked and installed', () async {
    final u = make();
    await u.check();
    expect(u.state, UpdateState.available);
    await u.run();
    expect(installed, ['abc']);
  });

  test('an old or equal version is not offered', () async {
    final u = make(current: '9.10.0');
    await u.check();
    expect(u.state, UpdateState.latest);
    await u.run();
    expect(installed, isEmpty);
  });

  test('a changed file is never installed', () async {
    hash = right.replaceFirst('b', 'c');
    final u = make();
    await u.check();
    await expectLater(u.run(), fails('bad_update'));
    expect(installed, isEmpty);
    expect(u.state, UpdateState.available);
  });

  test('a list without the right signature is refused by the core', () async {
    final u = make(read: (text, sig) => ask('update_read', {'text': text, 'signature': sig}));
    await expectLater(u.check(), fails('bad_update'));
    expect(u.state, UpdateState.idle);
  });

  test('a missing list is a problem with the connection', () => expectLater(make(path: '/none').check(), fails('network')));

  test('no update while a task is running', () async {
    final u = make();
    await u.check();
    Job.running++;
    addTearDown(() => Job.running--);
    await expectLater(u.run(), fails('busy'));
    expect(installed, isEmpty);
  });

  test('it looks by itself once a day, sooner when a new version waits, never when turned off', () async {
    await make(current: '9.10.0').checkNow();
    expect(asked.length, 2);
    await make(current: '9.10.0').checkNow();
    expect(asked.length, 2);
    await make().checkNow();
    expect(asked.length, 4);
    app.autoUpdate = false;
    await make().checkNow();
    expect(asked.length, 4);
  });

  test('an AppImage is replaced in one step, or not at all', () async {
    final old = File(p.join(dir.path, 'My app.AppImage'))..writeAsStringSync('old');
    final fresh = File(p.join(dir.path, 'fresh'))..writeAsStringSync('new');
    expect(await replaceAppImage(p.join(dir.path, 'none'), old.path), isFalse);
    expect(old.readAsStringSync(), 'old');
    expect(await replaceAppImage(fresh.path, old.path), isTrue);
    expect(old.readAsStringSync(), 'new');
    expect(old.statSync().modeString(), 'rwxr-xr-x');
    expect(dir.listSync().where((f) => p.basename(f.path).startsWith('.')), isEmpty);
  }, skip: !Platform.isLinux);

  test('the signed list names the AppImage of this computer', () {
    expect(File('tool/update_list.sh').readAsStringSync(), contains("'$appImageName'"));
  });

  testWidgets('settings show the main app and lead to changing it', (w) async {
    const system = MethodChannel('ingun/system');
    final calls = <MethodCall>[];
    var zip = 'other';
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(system, (c) async {
      calls.add(c);
      if (c.method == 'defaults') return {'zip': zip, '7z': 'us'};
      if (c.method == 'setDefaults') zip = 'us';
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(system, null));
    app.lang = 'th';
    for (final size in const [Size(340, 600), Size(1400, 800)]) {
      zip = 'other';
      w.view.physicalSize = size;
      w.view.devicePixelRatio = 1;
      addTearDown(w.view.reset);
      await w.pumpWidget(IngUnApp(key: UniqueKey()));
      await w.pump(const Duration(milliseconds: 100));
      await w.tap(find.byIcon(Icons.settings_outlined).last);
      await w.pump(const Duration(milliseconds: 400));
      expect(find.text('.7z'), findsOneWidget);
      expect(find.text(t('checkUpdate')), findsOneWidget);
      await w.ensureVisible(find.text(t('setMain')));
      await w.pump(const Duration(milliseconds: 400));
      await w.tap(find.text(t('setMain')));
      await w.pump(const Duration(milliseconds: 100));
      await w.pump(const Duration(milliseconds: 400));
      expect(calls.lastWhere((c) => c.method == 'setDefaults').arguments, ['zip']);
      expect(find.text(t('mainAlready')), findsOneWidget);
    }
    await w.pumpWidget(const SizedBox());
  });
}
