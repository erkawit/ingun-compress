/// Which app the system opens archives with.
library;

import 'dart:io';

import 'package:flutter/services.dart';

const _system = MethodChannel('ingun/system');

/// Android asks about each type on its own, so only the common ones are listed there.
final List<String> defaultTypes = Platform.isAndroid ? const ['zip', '7z', 'rar'] : const ['zip', '7z', 'rar', 'tar', 'gz', 'bz2', 'xz', 'zst'];

/// `us`, `other` or `none` for each type; null where the system has no such choice, or the app is not installed.
Future<Map<String, String>?> readDefaults() async {
  try {
    return await _system.invokeMapMethod<String, String>('defaults', defaultTypes);
  } on MissingPluginException {
    return null;
  }
}

/// macOS changes the types itself. Windows and Android show their own page, where the person decides.
Future<void> chooseDefaults(List<String> types) => _system.invokeMethod<void>('setDefaults', types);
