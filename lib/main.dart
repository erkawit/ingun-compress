import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;
import 'package:material_ui/material_ui.dart';

import 'files.dart';
import 'state.dart';
import 'theme.dart';
import 'ui/home.dart';
import 'update.dart';

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(['Anuphan'], await rootBundle.loadString('assets/fonts/OFL.txt'));
    yield LicenseEntryWithLineBreaks(['UnRAR'], await rootBundle.loadString('assets/unrar.txt'));
    yield LicenseEntryWithLineBreaks(['Rust'], await rootBundle.loadString('assets/rust.txt'));
  });
  await app.load();
  await paintTitleBar(app.theme.name);
  runApp(IngUnApp(files: args));
  unawaited(updater.checkNow());
}

class IngUnApp extends StatelessWidget {
  const IngUnApp({super.key, this.files = const []});

  /// Files to open at once, from a double click.
  final List<String> files;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: app,
        builder: (context, _) => MaterialApp(
          title: 'IngUn Compress',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(Brightness.light),
          darkTheme: buildTheme(Brightness.dark),
          themeMode: app.theme,
          locale: Locale(app.thai ? 'th' : 'en'),
          supportedLocales: const [Locale('th'), Locale('en')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          // Android otherwise draws a grey band behind the clock.
          builder: (context, child) => AnnotatedRegion(
            value: (Theme.of(context).brightness == Brightness.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
                .copyWith(statusBarColor: Colors.transparent),
            child: child!,
          ),
          home: HomePage(files: files),
        ),
      );
}
