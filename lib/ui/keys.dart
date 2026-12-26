import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../core.dart';
import '../files.dart';
import '../state.dart';
import '../text.dart';
import 'parts.dart';

class KeysPage extends StatelessWidget {
  // Not const: a page that never changes would keep its old language.
  // ignore: prefer_const_constructors_in_immutables
  KeysPage({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: app,
        builder: (context, _) => Page2(
          title: t('keysTitle'),
          sub: t('keysSub'),
          even: true,
          main: app.me == null ? _noKey(context) : _mine(context, app.me!),
          side: _people(context),
        ),
      );

  Widget _noKey(BuildContext context) => Panel(children: [
        Label(t('noKey')),
        Text(t('noKeySub')),
        const SizedBox(height: 16),
        Wrap(spacing: 10, runSpacing: 10, children: [
          FilledButton.icon(
              onPressed: () => showDialog<void>(context: context, builder: (_) => const _Create()),
              icon: const Icon(Icons.key, size: 20),
              label: Text(t('createKey'))),
          OutlinedButton(onPressed: () => _restore(context), child: Text(t('restoreKey'))),
        ]),
      ]);

  Widget _mine(BuildContext context, Person me) {
    final cs = Theme.of(context).colorScheme;
    return Panel(children: [
      Row(children: [
        CircleAvatar(backgroundColor: cs.primaryContainer, child: Icon(Icons.key, color: cs.onPrimaryContainer, size: 20)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(me.name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
            Text(t(app.unlocked ? 'keyOpen' : 'keyShut'), style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13.5)),
          ]),
        ),
        if (app.unlocked)
          TextButton(onPressed: app.lock, child: Text(t('lockNow')))
        else
          TextButton(onPressed: () => ensureUnlocked(context), child: Text(t('unlock'))),
      ]),
      const SizedBox(height: 14),
      CheckCode(me.fingerprint),
      const SizedBox(height: 16),
      Wrap(spacing: 10, runSpacing: 10, children: [
        FilledButton.icon(
          onPressed: () => _sendPublic(context, me),
          icon: Icon(canShare ? Icons.ios_share : Icons.save_alt, size: 18),
          label: Text(t(phone ? 'sendPublic' : 'savePublic')),
        ),
        OutlinedButton(onPressed: () => copyText(context, me.key, t('copied')), child: Text(t('copyPublic'))),
        OutlinedButton(onPressed: () => _backup(context, me), child: Text(t('backup'))),
        OutlinedButton(
            onPressed: () => showDialog<void>(context: context, builder: (_) => const _ChangePassword()), child: Text(t('changePassword'))),
      ]),
    ]);
  }

  Widget _people(BuildContext context) => Panel(children: [
        Label(t('people')),
        if (app.people.isEmpty) Text(t('noPeople')),
        for (final x in app.people)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: CircleAvatar(child: Text(x.name.characters.first.toUpperCase())),
            title: Text(x.name),
            subtitle: Text(x.fingerprint, style: const TextStyle(fontSize: 13)),
            trailing: IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: t('delete'),
              onPressed: () async {
                final yes = await showDialog<bool>(
                  context: context,
                  builder: (c) => AlertDialog(
                    title: Text(t('deletePerson', [x.name])),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(c, false), child: Text(t('cancel'))),
                      FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(t('delete'))),
                    ],
                  ),
                );
                if (yes ?? false) app.set(() => app.people.remove(x));
              },
            ),
          ),
        const SizedBox(height: 16),
        Wrap(spacing: 10, runSpacing: 10, children: [
          OutlinedButton.icon(
              onPressed: () async {
                final f = await tried(context, pickOne());
                if (f != null && context.mounted) await addPersonFile(context, f);
              },
              icon: const Icon(Icons.person_add_alt, size: 18),
              label: Text(t('addFromFile'))),
          OutlinedButton(
              onPressed: () async {
                final s = await showDialog<String>(context: context, builder: (_) => const _Paste());
                if (s != null && context.mounted) await addPerson(context, s);
              },
              child: Text(t('addFromText'))),
        ]),
      ]);

  Future<void> _sendPublic(BuildContext context, Person me) async {
    final n = cleanName(me.name);
    final name = '${n.isEmpty ? 'IngUn' : n}.ingunpub';
    try {
      if (phone) {
        final f = File(p.join(await outputFolder(null), name));
        await f.writeAsString(app.publicFile(me));
        final r = context.mounted ? context.findRenderObject() as RenderBox? : null;
        await share([f.path], subject: t('publicFrom', [me.name]), from: r == null ? null : r.localToGlobal(Offset.zero) & const Size(1, 1));
        return;
      }
      final s = await saveText(name, app.publicFile(me));
      if (s != null && context.mounted) say(context, t('fileSaved', [s]));
    } catch (e) {
      if (context.mounted) say(context, explain(e));
    }
  }

  Future<void> _backup(BuildContext context, Person me) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(t('backupTitle')),
        content: SizedBox(width: 420, child: Text(t('backupBody'))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(t('cancel'))),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(t('saveBackup'))),
        ],
      ),
    );
    if (!(yes ?? false)) return;
    try {
      final n = cleanName(me.name);
      final s = await saveText('${n.isEmpty ? 'IngUn' : n}.ingunkey', await File(app.keyFile).readAsString());
      if (s != null && context.mounted) say(context, t('fileSaved', [phone ? savedWhere('') : s]));
    } catch (e) {
      if (context.mounted) say(context, explain(e));
    }
  }

  Future<void> _restore(BuildContext context) async {
    final f = await tried(context, pickOne());
    if (f == null || !context.mounted) return;
    final ok = await showDialog<bool>(context: context, builder: (_) => _Restore(f));
    if ((ok ?? false) && context.mounted) say(context, t('keyRestored'));
  }
}

class CheckCode extends StatelessWidget {
  const CheckCode(this.code, {super.key});
  final String code;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(t('checkCode'), style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13.5)),
      const SizedBox(height: 4),
      SelectableText(code, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600, letterSpacing: 1)),
    ]);
  }
}

Future<void> addPersonFile(BuildContext context, String path) async {
  try {
    if (await File(path).length() > 1 << 20) throw CoreError('bad_key', '');
    final s = await File(path).readAsString();
    if (context.mounted) await addPerson(context, s);
  } catch (e) {
    if (context.mounted) say(context, e is CoreError ? explain(e) : errorText('bad_key'));
  }
}

/// Shows the check code of a public key and adds it under a chosen name.
Future<void> addPerson(BuildContext context, String text) async {
  final Map<String, dynamic> k;
  try {
    k = await ask('public_read', {'text': text}) as Map<String, dynamic>;
  } catch (e) {
    if (context.mounted) say(context, explain(e));
    return;
  }
  if (!context.mounted) return;
  if (k['id'] == app.me?.id) return say(context, t('ownKey'));
  final there = app.person(k['id']);
  if (there != null) return say(context, t('alreadyThere', [there.name]));
  final name = await showDialog<String>(context: context, builder: (_) => _Add(k));
  if (name == null) return;
  app.set(() => app.people.add(Person(k['id'], k['key'], k['fingerprint'], name)));
  if (context.mounted) say(context, t('personAdded', [name]));
}

/// A dialog with fields, one action and its error.
class _Form extends StatefulWidget {
  const _Form({required this.title, required this.action, required this.fields, required this.onGo, this.check});
  final String title, action;
  final List<Widget> fields;
  final String? Function()? check;
  final Future<void> Function() onGo;
  @override
  State<_Form> createState() => _FormState();
}

class _FormState extends State<_Form> {
  String? error;
  bool busy = false;
  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.title),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const SizedBox(height: 6),
              ...widget.fields,
              if (error != null) Hint(error!, icon: Icons.error_outline, warn: true),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: busy ? null : () => Navigator.pop(context), child: Text(t('cancel'))),
          FilledButton(
            onPressed: busy
                ? null
                : () async {
                    final bad = widget.check?.call();
                    if (bad != null) return setState(() => error = bad);
                    setState(() { busy = true; error = null; });
                    try {
                      await widget.onGo();
                    } catch (e) {
                      if (mounted) setState(() => error = explain(e));
                    } finally {
                      if (mounted) setState(() => busy = false);
                    }
                  },
            child: busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : Text(widget.action),
          ),
        ],
      );
}

class _Create extends StatefulWidget {
  const _Create();
  @override
  State<_Create> createState() => _CreateState();
}

class _CreateState extends State<_Create> {
  final name = TextEditingController(), a = TextEditingController(), b = TextEditingController();
  @override
  Widget build(BuildContext context) => _Form(
        title: t('createKey'),
        action: t('create'),
        check: () => name.text.trim().isEmpty ? t('yourName') : NewPassword.problem(a.text, b.text),
        onGo: () async {
          await app.createKey(name.text.trim(), a.text);
          if (context.mounted) Navigator.pop(context);
        },
        fields: [
          TextField(controller: name, autofocus: true, decoration: InputDecoration(labelText: t('yourName'), helperText: t('yourNameSub'))),
          const SizedBox(height: 16),
          NewPassword(first: a, second: b, label: t('keyPassword')),
          Hint(t('keyPasswordSub'), icon: Icons.info_outline),
        ],
      );
}

class _ChangePassword extends StatefulWidget {
  const _ChangePassword();
  @override
  State<_ChangePassword> createState() => _ChangePasswordState();
}

class _ChangePasswordState extends State<_ChangePassword> {
  final old = TextEditingController(), a = TextEditingController(), b = TextEditingController();
  @override
  Widget build(BuildContext context) => _Form(
        title: t('changePassword'),
        action: t('change'),
        check: () => NewPassword.problem(a.text, b.text),
        onGo: () async {
          await app.changePassword(old.text, a.text);
          if (!context.mounted) return;
          say(context, t('passwordChanged'));
          Navigator.pop(context);
        },
        fields: [
          PasswordField(control: old, label: t('oldPassword'), autofocus: true),
          const SizedBox(height: 16),
          NewPassword(first: a, second: b, label: t('newPassword')),
        ],
      );
}

class _Restore extends StatefulWidget {
  const _Restore(this.file);
  final String file;
  @override
  State<_Restore> createState() => _RestoreState();
}

class _RestoreState extends State<_Restore> {
  final c = TextEditingController();
  @override
  Widget build(BuildContext context) => _Form(
        title: t('restoreKey'),
        action: t('unlock'),
        onGo: () async {
          await app.restoreKey(widget.file, c.text);
          if (context.mounted) Navigator.pop(context, true);
        },
        fields: [PasswordField(control: c, label: t('keyPassword'), autofocus: true)],
      );
}

class _Add extends StatefulWidget {
  const _Add(this.k);
  final Map<String, dynamic> k;
  @override
  State<_Add> createState() => _AddState();
}

class _AddState extends State<_Add> {
  late final name = TextEditingController(text: widget.k['name'] is String ? widget.k['name'] as String : '');
  @override
  Widget build(BuildContext context) => _Form(
        title: t('addPerson'),
        action: t('add'),
        check: () => name.text.trim().isEmpty ? t('personName') : null,
        onGo: () async => Navigator.pop(context, name.text.trim()),
        fields: [
          TextField(controller: name, autofocus: true, decoration: InputDecoration(labelText: t('personName'))),
          const SizedBox(height: 16),
          CheckCode(widget.k['fingerprint']),
          Hint(t('compareCode'), icon: Icons.phone_outlined),
        ],
      );
}

class _Paste extends StatefulWidget {
  const _Paste();
  @override
  State<_Paste> createState() => _PasteState();
}

class _PasteState extends State<_Paste> {
  final c = TextEditingController();
  @override
  Widget build(BuildContext context) => _Form(
        title: t('addFromText'),
        action: t('add'),
        onGo: () async {
          await ask('public_read', {'text': c.text});
          if (context.mounted) Navigator.pop(context, c.text);
        },
        fields: [TextField(controller: c, autofocus: true, minLines: 4, maxLines: 8, decoration: InputDecoration(labelText: t('pasteKey')))],
      );
}
