import 'package:hooks/hooks.dart';
import 'package:native_toolchain_rust/native_toolchain_rust.dart';

/// Builds `core/` for whatever system the app is being built for.
void main(List<String> args) => build(
      args,
      (input, output) => const RustBuilder(assetName: 'core.dart', cratePath: 'core').run(input: input, output: output),
    );
