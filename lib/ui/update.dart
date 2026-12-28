import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core.dart';
import '../defaults.dart';
import '../files.dart';
import '../state.dart';
import '../text.dart';
import '../update.dart';
import 'parts.dart';

/// Starts the update, or shows the website where the app cannot do it.
Future<void> startUpdate(BuildContext context) async {
  if (Job.running > 0) return say(context, t('waitForJob'));
  await tried(context, updater.file == null ? openWithSystem(website) : updater.run());
}

/// One line above every page while a new version waits.
class UpdateBanner extends StatefulWidget {
  const UpdateBanner({super.key});
  @override
  State<UpdateBanner> createState() => _UpdateBannerState();
}

class _UpdateBannerState extends State<UpdateBanner> {
  bool hidden = false;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: updater,
        builder: (context, _) {
          final s = updater.state;
          final working = s == UpdateState.downloading || s == UpdateState.installing;
          if (!working && (hidden || s != UpdateState.available)) return const SizedBox.shrink();
          final cs = Theme.of(context).colorScheme;
          return Material(
            color: cs.primaryContainer,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 6, 6),
                child: Row(children: [
                  Icon(Icons.system_update_alt, size: 20, color: cs.onPrimaryContainer),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(t(working ? 'updating' : 'updateReady', [updater.latest!]), style: TextStyle(color: cs.onPrimaryContainer)),
                  ),
                  if (s == UpdateState.downloading)
                    TextButton(onPressed: updater.cancel, child: Text(t('cancel')))
                  else if (!working) ...[
                    TextButton(onPressed: () => startUpdate(context), child: Text(t('update'))),
                    IconButton(onPressed: () => setState(() => hidden = true), icon: const Icon(Icons.close, size: 18), tooltip: t('close')),
                  ],
                ]),
              ),
              if (working) LinearProgressIndicator(value: s == UpdateState.downloading ? updater.part : null, minHeight: 3),
            ]),
          );
        },
      );
}

class UpdatePanel extends StatelessWidget {
  // Not const, so that it follows the language.
  // ignore: prefer_const_constructors_in_immutables
  UpdatePanel({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: updater,
        builder: (context, _) {
          final s = updater.state;
          return Panel(children: [
            Label(t('updates')),
            Text(switch (s) {
              UpdateState.available => t('updateReady', [updater.latest!]),
              UpdateState.downloading || UpdateState.installing => t('updating', [updater.latest!]),
              UpdateState.checking => t('checking'),
              UpdateState.latest => t('isLatest', [version]),
              UpdateState.idle => t('thisVersion', [version]),
            }),
            const SizedBox(height: 12),
            if (s == UpdateState.downloading || s == UpdateState.installing) ...[
              LinearProgressIndicator(value: s == UpdateState.downloading ? updater.part : null, minHeight: 8, borderRadius: BorderRadius.circular(4)),
              const SizedBox(height: 12),
              OutlinedButton(onPressed: s == UpdateState.downloading ? updater.cancel : null, child: Text(t('cancel'))),
            ] else if (s == UpdateState.available) ...[
              FilledButton(onPressed: () => startUpdate(context), child: Text(t(updater.file == null ? 'openWebsite' : 'update'))),
              if (updater.file != null) Hint(t(Platform.isAndroid ? 'updateAsks' : 'updateRestarts')),
            ] else
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton(
                    onPressed: s == UpdateState.checking ? null : () => tried(context, updater.check()), child: Text(t('checkUpdate'))),
              ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: app.autoUpdate,
              onChanged: (v) => app.set(() => app.autoUpdate = v),
              title: Text(t('autoUpdate')),
              subtitle: Text(t('autoUpdateSub')),
            ),
          ]);
        },
      );
}

/// Shows which archives open with this app, and leads to changing it.
class DefaultsPanel extends StatefulWidget {
  // ignore: prefer_const_constructors_in_immutables
  DefaultsPanel({super.key});
  @override
  State<DefaultsPanel> createState() => _DefaultsPanelState();
}

class _DefaultsPanelState extends State<DefaultsPanel> {
  Map<String, String>? types;
  bool busy = false;
  late final AppLifecycleListener life;

  @override
  void initState() {
    super.initState();
    // The person comes back from the system's own page.
    life = AppLifecycleListener(onResume: load);
    load();
  }

  @override
  void dispose() {
    life.dispose();
    super.dispose();
  }

  Future<void> load() async {
    try {
      final x = await readDefaults();
      if (mounted) setState(() => types = x);
    } on PlatformException catch (e) {
      debugPrint('Defaults: $e');
    }
  }

  Future<void> choose(List<String> which) async {
    setState(() => busy = true);
    try {
      await chooseDefaults(which);
    } on Exception catch (e) {
      debugPrint('Defaults: $e');
      if (mounted) say(context, t(e is PlatformException && e.code == 'move' ? 'moveFirst' : 'defaultFailed'));
    }
    await load();
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final all = types;
    if (all == null) return const SizedBox.shrink();
    final cs = Theme.of(context).colorScheme;
    final left = [for (final x in all.entries) if (x.value != 'us') x.key];
    Widget chip(String x) => Chip(
          avatar: Icon(all[x] == 'us' ? Icons.check_circle : Icons.circle_outlined, size: 18, color: all[x] == 'us' ? cs.primary : cs.onSurfaceVariant),
          label: Text('.$x'),
        );
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Panel(children: [
        Label(t('mainApp')),
        if (Platform.isAndroid)
          for (final x in all.keys)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                chip(x),
                const Spacer(),
                if (all[x] != 'us') OutlinedButton(onPressed: busy ? null : () => choose([x]), child: Text(t(all[x] == 'other' ? 'clearOther' : 'setMain'))),
              ]),
            )
        else
          Wrap(spacing: 8, runSpacing: 8, children: [for (final x in all.keys) chip(x)]),
        if (left.isEmpty)
          Hint(t('mainAlready'), icon: Icons.check)
        else ...[
          if (!Platform.isAndroid) ...[
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton(onPressed: busy ? null : () => choose(left), child: Text(t('setMain'))),
            ),
          ],
          Hint(t(switch (Platform.operatingSystem) { 'android' => 'mainAndroid', 'macos' => 'mainMac', 'linux' => 'mainLinux', _ => 'mainWindows' })),
        ],
      ]),
    );
  }
}
