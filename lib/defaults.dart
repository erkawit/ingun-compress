/// Which app the system opens archives with.
library;

import 'dart:io';

import 'package:flutter/services.dart';

import 'linux.dart';

const _system = MethodChannel('ingun/system');

/// Tests stand in for the systems that answer on the channel.
final bool _testing = Platform.environment.containsKey('FLUTTER_TEST');

/// Android asks about each type on its own, so only the common ones are listed there.
final List<String> defaultTypes = Platform.isAndroid ? const ['zip', '7z', 'rar'] : const ['zip', '7z', 'rar', 'tar', 'gz', 'bz2', 'xz', 'zst'];

/// `us`, `other` or `none` for each type; null where the system has no such choice, or the app is not installed.
Future<Map<String, String>?> readDefaults() async {
  if (Platform.isLinux && !_testing) return LinuxDefaults().read(defaultTypes);
  try {
    return await _system.invokeMapMethod<String, String>('defaults', defaultTypes);
  } on MissingPluginException {
    return null;
  }
}

/// macOS and Linux change the types at once. Windows and Android show their own page, where the person decides.
Future<void> chooseDefaults(List<String> types) =>
    Platform.isLinux && !_testing ? LinuxDefaults().choose(types) : _system.invokeMethod<void>('setDefaults', types);
