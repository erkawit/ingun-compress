import 'package:hooks/hooks.dart';
import 'package:native_toolchain_rust/native_toolchain_rust.dart';

/// Builds `core/` for whatever system the app is being built for.
void main(List<String> args) => build(
      args,
      (input, output) => const RustBuilder(
        assetName: 'core.dart',
        cratePath: 'core',
        // The versions the app supports, so that the C and Rust parts agree on them.
        extraCargoEnvironmentVariables: {
          'IPHONEOS_DEPLOYMENT_TARGET': '15.0',
          'MACOSX_DEPLOYMENT_TARGET': '12.0',
          // The RAR reader otherwise calls lutimes, which Android has only from version 8.
          'CXXFLAGS_aarch64_linux_android': '-DUNIX_TIME_NS',
          'CXXFLAGS_armv7_linux_androideabi': '-DUNIX_TIME_NS',
          'CXXFLAGS_x86_64_linux_android': '-DUNIX_TIME_NS',
        },
      ).run(input: input, output: output),
    );
