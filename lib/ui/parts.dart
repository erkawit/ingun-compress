import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../core.dart';
import '../files.dart';
import '../state.dart';
import '../text.dart';

void say(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text), width: min(420, MediaQuery.sizeOf(context).width - 24)));
}

String explain(Object e) => e is CoreError ? errorText(e.code) : errorText('io');

/// The answer, or null after telling the person what went wrong.
Future<T?> tried<T>(BuildContext context, Future<T> work) async {
  try {
    return await work;
  } catch (e) {
    if (context.mounted) say(context, explain(e));
    return null;
  }
}

Future<void> copyText(BuildContext context, String text, String done) async {
  try {
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) say(context, done);
  } on PlatformException {
    if (context.mounted) say(context, t('copyFailed'));
  }
}

/// A page that uses the whole window: files on the left and choices on the
/// right, or one under the other where there is little room.
class Page2 extends StatelessWidget {
  const Page2({super.key, required this.title, required this.sub, required this.main, this.side, this.even = false});
  final String title, sub;
  final Widget main;
  final Widget? side;

  /// Two equal columns that scroll, for pages without a list of files.
  final bool even;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final wide = box.maxWidth >= 820 && box.maxHeight >= 420;
        final th = Theme.of(context);
        final pad = box.maxWidth < 600 ? 16.0 : 24.0;
        final head = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Semantics(header: true, child: Text(title, style: th.textTheme.headlineSmall!.copyWith(fontWeight: FontWeight.w700))),
          const SizedBox(height: 2),
          Text(sub, style: TextStyle(color: th.colorScheme.onSurfaceVariant)),
        ]);
        if (!wide) {
          return SingleChildScrollView(
            padding: EdgeInsets.all(pad),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              head,
              const SizedBox(height: 18),
              main,
              if (side != null) ...[const SizedBox(height: 16), side!],
            ]),
          );
        }
        return Padding(
          padding: EdgeInsets.all(pad),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            head,
            const SizedBox(height: 18),
            Expanded(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Expanded(child: even ? SingleChildScrollView(child: main) : main),
                if (side != null) ...[
                  const SizedBox(width: 18),
                  if (even)
                    Expanded(child: SingleChildScrollView(child: side))
                  else
                    SizedBox(width: box.maxWidth >= 1400 ? 440 : 380, child: Align(alignment: Alignment.topCenter, child: side)),
                ],
              ]),
            ),
          ]),
        );
      });
}

class Panel extends StatelessWidget {
  const Panel({super.key, required this.children, this.foot});
  final List<Widget> children;

  /// Stays in sight under the rest, which scrolls when there is little room.
  final Widget? foot;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final fits = box.hasBoundedHeight;
        final body = Padding(
          padding: EdgeInsets.fromLTRB(18, 18, 18, foot == null ? 18 : 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: children),
        );
        return _Card(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            if (fits) Flexible(child: SingleChildScrollView(child: body)) else body,
            if (foot != null) Padding(padding: const EdgeInsets.fromLTRB(18, 6, 18, 18), child: foot),
          ]),
        );
      });
}

class _Card extends StatelessWidget {
  const _Card({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: cs.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: cs.outlineVariant)),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}

/// A heading over many rows. Fills the height it is given, or grows inside a page that scrolls.
class ListPanel extends StatelessWidget {
  const ListPanel({super.key, required this.head, required this.count, required this.row});
  final Widget head;
  final int count;
  final Widget Function(int) row;

  /// A page that scrolls builds every row, so it shows only the first ones.
  static const most = 200;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final fill = box.hasBoundedHeight;
        final top = Padding(padding: const EdgeInsets.fromLTRB(18, 14, 18, 10), child: head);
        return _Card(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: fill ? MainAxisSize.max : MainAxisSize.min, children: [
            top,
            const Divider(),
            if (fill)
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.fromLTRB(18, 6, 12, 12),
                  itemExtent: 48,
                  itemCount: count,
                  itemBuilder: (_, i) => row(i),
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 6, 12, 12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  for (var i = 0; i < min(count, most); i++) row(i),
                  if (count > most) Hint(t('more', [count - most])),
                ]),
              ),
          ]),
        );
      });
}

class Label extends StatelessWidget {
  const Label(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(text, style: const TextStyle(fontWeight: FontWeight.w600)));
}

class Hint extends StatelessWidget {
  const Hint(this.text, {super.key, this.icon, this.warn = false});
  final String text;
  final IconData? icon;
  final bool warn;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final c = warn ? cs.error : cs.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (icon != null) Padding(padding: const EdgeInsets.only(right: 8, top: 1), child: Icon(icon, size: 18, color: c)),
        Expanded(child: Text(text, style: TextStyle(color: c, fontSize: 13.5, height: 1.45))),
      ]),
    );
  }
}

/// One choice out of a few, shown as equal buttons.
class Choice<T> extends StatelessWidget {
  const Choice({super.key, required this.value, required this.options, required this.onChanged});
  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => SegmentedButton<T>(
        segments: [
          for (final o in options.entries)
            ButtonSegment(value: o.key, label: FittedBox(fit: BoxFit.scaleDown, child: Text(o.value, maxLines: 1))),
        ],
        selected: {value},
        showSelectedIcon: false,
        expandedInsets: EdgeInsets.zero,
        style: SegmentedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          minimumSize: const Size(0, 44),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          selectedBackgroundColor: Theme.of(context).colorScheme.primaryContainer,
          selectedForegroundColor: Theme.of(context).colorScheme.onPrimaryContainer,
          side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
        ),
        onSelectionChanged: (s) => onChanged(s.first),
      );
}

/// The empty state that takes files.
class DropZone extends StatelessWidget {
  const DropZone({super.key, required this.icon, required this.text, required this.buttons, required this.onTap});
  final IconData icon;
  final String text;
  final List<Widget> buttons;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, box) => Material(
        color: cs.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: cs.outlineVariant, width: 1.5)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Center(
            heightFactor: box.hasBoundedHeight ? null : 1,
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                CircleAvatar(radius: 40, backgroundColor: cs.primaryContainer, child: Icon(icon, size: 40, color: cs.onPrimaryContainer)),
                const SizedBox(height: 18),
                Text(text, textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                const SizedBox(height: 20),
                Wrap(spacing: 10, runSpacing: 10, alignment: WrapAlignment.center, children: buttons),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class Picked {
  Picked(this.path, this.dir, this.size);
  final String path;
  final bool dir;
  final int size;
  String get name => p.basename(path);
}

class FileRow extends StatelessWidget {
  const FileRow({super.key, required this.name, required this.detail, this.dir = false, this.onRemove, this.warn = false});
  final String name, detail;
  final bool dir, warn;
  final VoidCallback? onRemove;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SizedBox(
      height: 48,
      child: Row(children: [
        FileIcon(name: name, dir: dir),
        const SizedBox(width: 12),
        Expanded(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis)),
        const SizedBox(width: 12),
        Text(detail, style: TextStyle(color: warn ? cs.error : cs.onSurfaceVariant, fontSize: 13.5)),
        if (onRemove != null) IconButton(onPressed: onRemove, icon: const Icon(Icons.close, size: 18), tooltip: t('remove')),
      ]),
    );
  }
}

class FileIcon extends StatelessWidget {
  const FileIcon({super.key, required this.name, required this.dir});
  final String name;
  final bool dir;
  @override
  Widget build(BuildContext context) {
    final icon = dir ? Icons.folder_rounded : iconFor(name);
    final color = switch (icon) {
      Icons.folder_rounded => const Color(0xFFE5A93C),
      Icons.image_outlined => const Color(0xFF3B82F6),
      Icons.lock_outline || Icons.folder_zip_outlined => Theme.of(context).colorScheme.primary,
      Icons.movie_outlined => const Color(0xFFA855F7),
      Icons.music_note_outlined => const Color(0xFFEC4899),
      Icons.picture_as_pdf_outlined => const Color(0xFFE05252),
      Icons.article_outlined => const Color(0xFF5B8DB8),
      _ => Theme.of(context).colorScheme.onSurfaceVariant,
    };
    return Icon(icon, size: 22, color: color);
  }
}

IconData iconFor(String name) {
  final x = extOf(name);
  if (pictureExt.contains(x) || const {'heic', 'heif', 'avif', 'svg'}.contains(x)) return Icons.image_outlined;
  if (x == 'ingun') return Icons.lock_outline;
  if (archiveExt.contains(x)) return Icons.folder_zip_outlined;
  if (const {'mp4', 'mov', 'mkv', 'avi', 'webm', 'wmv', 'm4v'}.contains(x)) return Icons.movie_outlined;
  if (const {'mp3', 'wav', 'flac', 'm4a', 'ogg', 'aac'}.contains(x)) return Icons.music_note_outlined;
  if (x == 'pdf') return Icons.picture_as_pdf_outlined;
  if (const {'doc', 'docx', 'xls', 'xlsx', 'ppt', 'pptx', 'odt', 'ods', 'odp', 'txt', 'csv', 'rtf', 'md'}.contains(x)) return Icons.article_outlined;
  return Icons.insert_drive_file_outlined;
}

/// Progress with a way out, in place of the main button.
class Working extends StatelessWidget {
  const Working(this.job, {super.key});
  final Job job;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: job,
        builder: (context, _) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(
              child: Text(job.cancelled ? t('cancelling') : (job.name.isEmpty ? t('working') : p.basename(job.name)),
                  maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
            if (job.part != null) Text('${(job.part! * 100).floor()}%'),
          ]),
          const SizedBox(height: 8),
          LinearProgressIndicator(value: job.part, minHeight: 8, borderRadius: BorderRadius.circular(4)),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: job.cancelled ? null : job.cancel, child: Text(t('cancel'))),
        ]),
      );
}

/// Where the result goes. Phones have one fixed place, unless the page brings its own way to [choose].
class SaveTo extends StatelessWidget {
  const SaveTo({super.key, required this.folder, required this.onChanged, this.choose});
  final String? folder;
  final VoidCallback? choose;
  final ValueChanged<String> onChanged;
  @override
  Widget build(BuildContext context) {
    if (phone && choose == null) return Hint(savedWhere(''), icon: Icons.folder_outlined);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Label(t('saveTo')),
      Tooltip(message: folder ?? '', child: Text(folder ?? '-', maxLines: 2, overflow: TextOverflow.ellipsis)),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        onPressed: choose ??
            () async {
              final d = await tried(context, pickFolder(from: folder));
              if (d != null) onChanged(d);
            },
        icon: const Icon(Icons.folder_open, size: 18),
        label: Text(t('chooseFolder')),
      ),
    ]);
  }
}

/// Leads to a result: in IngUn Explorer where that is installed, else in the system's file manager.
class ShowButton extends StatefulWidget {
  const ShowButton(this.path, {super.key});
  final String path;
  @override
  State<ShowButton> createState() => _ShowButtonState();
}

class _ShowButtonState extends State<ShowButton> {
  final explorer = hasExplorer();

  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: explorer,
        builder: (context, s) {
          final has = s.data ?? false;
          // Phones have no file manager that every one of them could be asked for.
          if (!has && phone) return const SizedBox();
          return OutlinedButton.icon(
            onPressed: () => tried(context, has ? showInExplorer(widget.path) : reveal(widget.path)),
            icon: const Icon(Icons.folder_open, size: 18),
            label: Text(t(has ? 'showInExplorer' : 'showInFolder')),
          );
        },
      );
}

class ResultButtons extends StatelessWidget {
  const ResultButtons({super.key, required this.paths, required this.onAgain, this.place, this.shareable = true});
  final List<String> paths;

  /// Where the result is for other apps, when that is not the first of [paths].
  final String? place;
  final VoidCallback onAgain;
  final bool shareable;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Wrap(spacing: 10, runSpacing: 10, children: [
          if (shareable && canShare)
            Builder(
              builder: (context) => FilledButton.icon(
                onPressed: () async {
                  final r = context.findRenderObject()! as RenderBox;
                  try {
                    await share(paths, from: r.localToGlobal(Offset.zero) & r.size);
                  } catch (e) {
                    if (context.mounted) say(context, explain(e));
                  }
                },
                icon: const Icon(Icons.ios_share, size: 18),
                label: Text(t('share')),
              ),
            ),
          if (paths.isNotEmpty) ShowButton(place ?? paths.first),
          OutlinedButton(onPressed: onAgain, child: Text(t('again'))),
        ]),
      );
}

// ---- Passwords

const minPassword = 8;

/// Rough guessing cost in bits: letters repeated or in a row count little.
double strength(String s) {
  var pool = 0;
  if (s.contains(RegExp('[a-z]'))) pool += 26;
  if (s.contains(RegExp('[A-Z]'))) pool += 26;
  if (s.contains(RegExp('[0-9]'))) pool += 10;
  if (s.contains(RegExp(r'[^a-zA-Z0-9]'))) pool += 33;
  if (pool == 0) return 0;
  var n = 0.0;
  final u = s.codeUnits;
  for (var i = 0; i < u.length; i++) {
    final step = i == 0 ? 9 : (u[i] - u[i - 1]).abs();
    n += step <= 1 || u.indexOf(u[i]) < i ? .4 : 1;
  }
  const common = ['password', '123456', 'qwerty', 'iloveyou', 'admin', 'รหัสผ่าน'];
  if (common.any(s.toLowerCase().contains)) n /= 2;
  return n * log(pool) / ln2;
}

/// Five groups of four, about 98 bits, without letters that look alike.
String makePassword() {
  const set = 'abcdefghjkmnpqrstuvwxyzACDEFGHJKLMNPQR234679';
  final r = Random.secure();
  return List.generate(5, (_) => List.generate(4, (_) => set[r.nextInt(set.length)]).join()).join('-');
}

class PasswordField extends StatefulWidget {
  const PasswordField({super.key, required this.control, required this.label, this.helper, this.error, this.onSubmit, this.autofocus = false, this.visible});
  final TextEditingController control;
  final String label;
  final String? helper, error;
  final VoidCallback? onSubmit;
  final bool autofocus;

  /// Shared between two fields that show and hide together.
  final ValueNotifier<bool>? visible;
  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  late final visible = widget.visible ?? ValueNotifier(false);
  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: visible,
        builder: (context, on, _) => TextField(
          controller: widget.control,
          obscureText: !on,
          autofocus: widget.autofocus,
          enableSuggestions: false,
          autocorrect: false,
          onSubmitted: (_) => widget.onSubmit?.call(),
          decoration: InputDecoration(
            labelText: widget.label,
            helperText: widget.helper,
            errorText: widget.error,
            suffixIcon: IconButton(
              onPressed: () => visible.value = !on,
              icon: Icon(on ? Icons.visibility_off_outlined : Icons.visibility_outlined),
              tooltip: t(on ? 'hide' : 'show'),
            ),
          ),
        ),
      );
}

/// Two fields for a new password, with its strength and a generator.
class NewPassword extends StatefulWidget {
  const NewPassword({super.key, required this.first, required this.second, this.label});
  final TextEditingController first, second;
  final String? label;

  static String? problem(String a, String b) => a.runes.length < minPassword
      ? t('short', [minPassword])
      : a != b
          ? t('mismatch')
          : null;

  @override
  State<NewPassword> createState() => _NewPasswordState();
}

class _NewPasswordState extends State<NewPassword> {
  final visible = ValueNotifier(false);
  late final both = Listenable.merge([widget.first, widget.second]);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: both,
        builder: (context, _) {
          final cs = Theme.of(context).colorScheme;
          final a = widget.first.text, b = widget.second.text;
          final s = strength(a);
          final (word, color) = a.runes.length < minPassword
              ? (t('short', [minPassword]), cs.error)
              : s < 40
                  ? (t('weak'), cs.error)
                  : s < 65
                      ? (t('fair'), const Color(0xFFB7791F))
                      : (t('strong'), cs.primary);
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            PasswordField(control: widget.first, label: widget.label ?? t('password'), visible: visible),
            if (a.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(children: [
                  Expanded(
                    child: LinearProgressIndicator(value: (s / 90).clamp(.05, 1), color: color, minHeight: 5, borderRadius: BorderRadius.circular(3)),
                  ),
                  const SizedBox(width: 10),
                  Text(word, style: TextStyle(color: color, fontSize: 13)),
                ]),
              ),
            const SizedBox(height: 10),
            PasswordField(
                control: widget.second, label: t('passwordAgain'), visible: visible, error: b.isNotEmpty && a != b ? t('mismatch') : null),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () {
                  final x = makePassword();
                  widget.first.text = x;
                  widget.second.text = x;
                  visible.value = true;
                  copyText(context, x, t('generated'));
                },
                icon: const Icon(Icons.casino_outlined, size: 18),
                label: Text(t('generate')),
              ),
            ),
          ]);
        },
      );
}

/// Asks for the key password when the key is locked. True once it is open.
Future<bool> ensureUnlocked(BuildContext context) async {
  if (app.unlocked) {
    app.used();
    return true;
  }
  return await showDialog<bool>(context: context, builder: (_) => const _Unlock()) ?? false;
}

class _Unlock extends StatefulWidget {
  const _Unlock();
  @override
  State<_Unlock> createState() => _UnlockState();
}

class _UnlockState extends State<_Unlock> {
  final c = TextEditingController();
  String? error;
  bool busy = false;

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  Future<void> go() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await app.unlock(c.text);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() { busy = false; error = explain(e); });
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(t('unlockTitle')),
        content: SizedBox(width: 360, child: PasswordField(control: c, label: t('keyPassword'), error: error, autofocus: true, onSubmit: go)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(t('cancel'))),
          FilledButton(onPressed: busy ? null : go, child: Text(t('unlock'))),
        ],
      );
}
