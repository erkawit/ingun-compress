import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../core.dart';
import '../files.dart';
import '../text.dart';
import 'parts.dart';

class PicturesPage extends StatefulWidget {
  const PicturesPage({super.key});
  @override
  State<PicturesPage> createState() => PicturesPageState();
}

class PicturesPageState extends State<PicturesPage> {
  final files = <Picked>[];
  String format = 'same';
  double quality = 75;
  int side = 0;
  bool keepInfo = false;
  String? folder, error;
  Job? job;
  List<Map<String, dynamic>>? done;

  Future<void> add(List<String> paths) async {
    if (job != null) return say(context, t('waitForJob'));
    if (done != null) reset();
    for (final x in paths) {
      if (files.any((f) => f.path == x) || !pictureExt.contains(extOf(x))) continue;
      final f = Picked(x, false, await sizeOf(x));
      if (!mounted) return;
      setState(() => files.add(f));
    }
    if (files.isEmpty) {
      if (paths.isNotEmpty && mounted) say(context, errorText('unsupported'));
      return;
    }
    folder ??= phone ? null : await outputFolder(files.first.path);
    if (mounted) setState(() => error = null);
  }

  /// Starts over with these, unlike [add].
  Future<void> begin(List<String> paths) async {
    if (job == null) reset();
    await add(paths);
  }

  void reset() => setState(() {
        files.clear();
        done = null;
        error = null;
        folder = null;
      });

  Future<void> pick() async => add(await tried(context, pickPictures()) ?? []);

  Future<void> go() async {
    final j = Job();
    setState(() { job = j; error = null; });
    try {
      final r = await j.run('pictures', {
        'inputs': [for (final f in files) f.path],
        'dest': folder ?? await outputFolder(files.first.path),
        'options': {'format': format, 'quality': quality.round(), 'max_side': side, 'keep_info': keepInfo},
      });
      final l = (r as List).cast<Map<String, dynamic>>();
      for (final x in l) {
        if (x['path'] != null) x['place'] = await publish(x['path'] as String);
      }
      if (mounted) setState(() => done = l);
    } catch (e) {
      if (mounted && !(e is CoreError && e.code == 'cancelled')) setState(() => error = explain(e));
    } finally {
      if (mounted) setState(() => job = null);
    }
  }

  String _outcome(Map<String, dynamic> r) => switch (r['state']) {
        'smaller' => '${bytes(r['from'])} → ${bytes(r['to'])}',
        'kept' => t('s_kept'),
        'animated' => t('s_animated'),
        final String code => errorText(code),
        _ => '',
      };

  @override
  Widget build(BuildContext context) {
    final busy = job != null;
    final total = files.fold(0, (a, f) => a + f.size);
    final allPng = files.isNotEmpty && files.every((f) => const {'png', 'gif', 'bmp', 'tif', 'tiff', 'ico'}.contains(extOf(f.path)));
    final png = format == 'png' || format == 'same' && allPng;
    return Page2(
      title: t('picturesTitle'),
      sub: t('picturesSub'),
      main: files.isEmpty
          ? DropZone(
              icon: Icons.photo_size_select_large,
              text: t(phone ? 'pickPicturesHint' : 'dropPictures'),
              onTap: pick,
              buttons: [FilledButton.icon(onPressed: pick, icon: const Icon(Icons.add_photo_alternate_outlined, size: 20), label: Text(t('addPictures')))],
            )
          : ListPanel(
              head: Row(children: [
                Expanded(child: Text(t('nItems', [files.length, bytes(total)]), style: const TextStyle(fontWeight: FontWeight.w600))),
                if (!busy && done == null) ...[
                  IconButton(onPressed: pick, icon: const Icon(Icons.add_photo_alternate_outlined), tooltip: t('addPictures')),
                  IconButton(onPressed: reset, icon: const Icon(Icons.delete_sweep_outlined), tooltip: t('clear')),
                ],
              ]),
              count: done?.length ?? files.length,
              row: (i) {
                if (done != null) {
                  final r = done![i];
                  return FileRow(name: p.basename(r['source']), detail: _outcome(r), warn: !const {'smaller', 'kept', 'animated'}.contains(r['state']));
                }
                final f = files[i];
                return FileRow(
                    name: f.name,
                    detail: bytes(f.size),
                    onRemove: busy ? null : () => files.length == 1 ? reset() : setState(() => files.remove(f)));
              }),
      side: files.isEmpty
          ? null
          : done != null
              ? _result(context)
              : Panel(foot: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                  if (error != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: Hint(error!, icon: Icons.error_outline, warn: true)),
                  if (busy)
                    Working(job!)
                  else
                    FilledButton.icon(onPressed: go, icon: const Icon(Icons.photo_size_select_large, size: 20), label: Text(t('doShrink'))),
                ]), children: [
                  AbsorbPointer(
                    absorbing: busy,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Label(t('saveAs')),
                      Choice(
                          value: format,
                          options: {'same': t('same'), 'webp': 'WebP', 'jpg': 'JPG', 'png': 'PNG'},
                          onChanged: (v) => setState(() => format = v)),
                      const SizedBox(height: 16),
                      if (png)
                        Hint(t('pngLossless'), icon: Icons.info_outline)
                      else ...[
                        Row(children: [Expanded(child: Label(t('quality'))), Text('${quality.round()}')]),
                        Slider(value: quality, min: 20, max: 95, divisions: 15, label: '${quality.round()}', onChanged: (v) => setState(() => quality = v)),
                      ],
                      const SizedBox(height: 12),
                      Label(t('size')),
                      Choice(
                          value: side,
                          options: {0: t('keepSize'), 3840: '3840', 1920: '1920', 1080: '1080'},
                          onChanged: (v) => setState(() => side = v)),
                      const SizedBox(height: 8),
                      SwitchListTile(
                        value: keepInfo,
                        onChanged: (v) => setState(() => keepInfo = v),
                        contentPadding: EdgeInsets.zero,
                        title: Text(t('keepInfo')),
                        subtitle: Text(t('keepInfoSub'), style: const TextStyle(fontSize: 13)),
                      ),
                      const SizedBox(height: 8),
                      SaveTo(folder: folder, onChanged: (d) => setState(() => folder = d)),
                    ]),
                  ),
                ]),
    );
  }

  Widget _result(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final ok = done!.where((r) => r['path'] != null).toList();
    final from = ok.fold(0, (a, r) => a + (r['from'] as int)), to = ok.fold(0, (a, r) => a + (r['to'] as int));
    final less = from == 0 ? 0 : ((1 - to / from) * 100).floor();
    if (ok.isEmpty) return Panel(children: [Hint(errorText('empty')), ResultButtons(paths: const [], onAgain: reset, shareable: false)]);
    return Panel(children: [
      Row(children: [
        Icon(Icons.check_circle, color: cs.primary, size: 28),
        const SizedBox(width: 10),
        Text(t('done'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
      ]),
      const SizedBox(height: 14),
      Text(t('shrunk', [ok.length, bytes(from), bytes(to)])),
      if (less > 0) Text(t('saved', [less]), style: TextStyle(color: cs.primary, fontSize: 22, fontWeight: FontWeight.w700)),
      Hint(savedWhere(ok.first['path']), icon: Icons.folder_outlined),
      ResultButtons(paths: [for (final r in ok) r['path'] as String], place: ok.first['place'], onAgain: reset),
    ]);
  }
}
