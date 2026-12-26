/// The bridge to the Rust half in `core/`.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:isolate';

import 'package:ffi/ffi.dart';
import 'package:flutter/foundation.dart';

@Native<Pointer<Utf8> Function(Pointer<Utf8>)>(symbol: 'ingun_call')
external Pointer<Utf8> _call(Pointer<Utf8> ask);
@Native<Pointer<Utf8> Function(Uint64, Int32)>(symbol: 'ingun_job')
external Pointer<Utf8> _job(int id, int what);
@Native<Void Function(Pointer<Utf8>)>(symbol: 'ingun_free')
external void _free(Pointer<Utf8> s);

/// A failure from the core. [code] has a text in `text.dart` under `e_code`.
class CoreError implements Exception {
  CoreError(this.code, this.detail);
  final String code, detail;
  @override
  String toString() => '$code: $detail';
}

String _take(Pointer<Utf8> p) {
  final s = p.toDartString();
  _free(p);
  return s;
}

String _run(String ask) {
  final p = ask.toNativeUtf8();
  try {
    return _take(_call(p));
  } finally {
    // The question may hold a password.
    p.cast<Uint8>().asTypedList(p.length).fillRange(0, p.length, 0);
    malloc.free(p);
  }
}

/// Asks the core on another thread, so the interface keeps moving.
Future<dynamic> ask(String what, [Map<String, Object?> args = const {}]) async {
  final text = jsonEncode({'do': what, ...args});
  final r = jsonDecode(await Isolate.run(() => _run(text))) as Map<String, dynamic>;
  if (r['error'] != null) throw CoreError(r['error'] as String, '${r['detail']}');
  return r['ok'];
}

/// A long task with progress that can be cancelled.
class Job extends ChangeNotifier {
  /// How many are at work now.
  static int running = 0;
  static int _next = DateTime.now().microsecondsSinceEpoch;
  final int id = _next++;
  double? part;
  String name = '';
  bool cancelled = false;

  Future<dynamic> run(String what, Map<String, Object?> args) async {
    running++;
    final t = Timer.periodic(const Duration(milliseconds: 120), (_) {
      final j = jsonDecode(_take(_job(id, 0))) as Map<String, dynamic>;
      final total = j['total'] as int;
      part = total == 0 ? null : ((j['done'] as int) / total).clamp(0.0, 1.0);
      name = j['name'] as String;
      notifyListeners();
    });
    try {
      return await ask(what, {'job': id, ...args});
    } finally {
      running--;
      t.cancel();
      _take(_job(id, 2));
    }
  }

  void cancel() {
    cancelled = true;
    _take(_job(id, 1));
    notifyListeners();
  }
}
