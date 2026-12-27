// Runs on a Mac after installer/mac/build.sh: puts the built app over an old one, as an update does.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ingun_compress/update.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory dir;
  late String app, image;
  setUp(() {
    dir = Directory.systemTemp.createTempSync('ingun');
    app = p.join(dir.path, 'IngUn Compress.app');
    File(p.join(app, 'Contents', 'old')).createSync(recursive: true);
    image = p.join((Directory(p.join(dir.path, 'download'))..createSync()).path, 'IngUn-Compress.dmg');
  });
  tearDown(() => dir.deleteSync(recursive: true));

  List<String> left() => [for (final x in dir.listSync()) p.basename(x.path)]..sort();

  test('an update replaces the whole app', () async {
    File('dist/IngUn-Compress.dmg').copySync(image);
    expect(await replaceMacApp(image, app), isTrue);
    expect(File(p.join(app, 'Contents', 'old')).existsSync(), isFalse);
    expect(Process.runSync('codesign', ['--verify', '--deep', '--strict', app]).exitCode, 0);
    expect(left(), ['IngUn Compress.app', 'download']);
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('a broken image leaves the old app alone', () async {
    File(image).writeAsStringSync('nothing');
    expect(await replaceMacApp(image, app), isFalse);
    expect(File(p.join(app, 'Contents', 'old')).existsSync(), isTrue);
    expect(left(), ['IngUn Compress.app', 'download']);
  });
}
