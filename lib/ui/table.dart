import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../files.dart';
import '../state.dart';
import '../text.dart';
import 'parts.dart';

/// A file or folder in a table, on disk or inside an archive.
class Item {
  const Item({required this.id, required this.name, required this.dir, required this.size, this.time});

  /// The path
  final String id;
  final String name;
  final bool dir;

  /// Unknown for folders on disk.
  final int? size;
  final DateTime? time;
}

enum SortBy { name, size, kind, time }

String kindOf(Item x) {
  if (x.dir) return t('folder');
  final e = extOf(x.name);
  return e.isEmpty ? t('file') : t('fileKind', [e.toUpperCase()]);
}

/// Day, month and year the way each language writes them; Thai counts Buddhist years.
String when(DateTime d) {
  final time = '${d.hour}:${d.minute.toString().padLeft(2, '0')}';
  return app.thai
      ? '${d.day}/${d.month}/${d.year + 543} $time'
      : '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')} ${time.padLeft(5, '0')}';
}

final _parts = RegExp(r'\d+|\D+');

/// Puts "9. b" before "10. a", as people expect.
int compareNames(String a, String b) {
  final x = _parts.allMatches(a.toLowerCase()).map((m) => m[0]!).toList();
  final y = _parts.allMatches(b.toLowerCase()).map((m) => m[0]!).toList();
  for (var i = 0; i < x.length && i < y.length; i++) {
    final m = BigInt.tryParse(x[i]), n = BigInt.tryParse(y[i]);
    final c = m != null && n != null ? m.compareTo(n) : x[i].compareTo(y[i]);
    if (c != 0) return c;
  }
  return x.length != y.length ? x.length - y.length : a.compareTo(b);
}

List<Item> sorted(Iterable<Item> items, SortBy by, bool down) {
  final l = items.toList();
  l.sort((a, b) {
    // Folders stay together at the top.
    if (a.dir != b.dir) return a.dir ? -1 : 1;
    final c = switch (by) {
      SortBy.name => 0,
      SortBy.size => (a.size ?? 0).compareTo(b.size ?? 0),
      SortBy.kind => extOf(a.name).compareTo(extOf(b.name)),
      SortBy.time => (a.time?.millisecondsSinceEpoch ?? 0).compareTo(b.time?.millisecondsSinceEpoch ?? 0),
    };
    final r = c != 0 ? c : compareNames(a.name, b.name);
    return down ? -r : r;
  });
  return l;
}

/// Rows with columns to sort by. Click, Ctrl, Shift, arrows, Enter and
/// Backspace work as in other file managers. On phones a tap opens and a long
/// press chooses.
class ItemTable extends StatefulWidget {
  const ItemTable({
    super.key,
    required this.items,
    required this.chosen,
    required this.onChosen,
    required this.onOpen,
    this.onUp,
    this.onMenu,
    this.empty = '',
    this.times = true,
    this.autofocus = false,
    this.place,
    this.opens,
  });
  final List<Item> items;
  final Set<String> chosen;
  final ValueChanged<Set<String>> onChosen;
  final ValueChanged<Item> onOpen;
  final VoidCallback? onUp;
  final void Function(Item, Offset)? onMenu;
  final String empty;

  /// Whether the time of change is known.
  final bool times;
  final bool autofocus;

  /// The folder shown. A new one starts at the top; the same one stays where it was.
  final String? place;

  /// Whether a tap on a phone opens this file rather than choosing it. Folders always open.
  final bool Function(Item)? opens;
  @override
  State<ItemTable> createState() => _ItemTableState();
}

const headHeight = 40.0;

/// On phones a row has two lines and room for a finger.
double rowHeight(BuildContext context) => phone ? 24 + MediaQuery.textScalerOf(context).scale(34) : 40;

class _ItemTableState extends State<ItemTable> {
  final focus = FocusNode(), scroll = ScrollController();
  SortBy by = SortBy.name;
  bool down = false;
  late List<Item> rows = sorted(widget.items, by, down);
  int? anchor, cursor;
  String? lastId;
  DateTime lastTap = DateTime(0);

  @override
  void didUpdateWidget(ItemTable old) {
    super.didUpdateWidget(old);
    if (identical(old.items, widget.items)) return;
    rows = sorted(widget.items, by, down);
    anchor = cursor = null;
    if (old.place != widget.place && scroll.hasClients) scroll.jumpTo(0);
  }

  @override
  void dispose() {
    focus.dispose();
    scroll.dispose();
    super.dispose();
  }

  void sort(SortBy x) => setState(() {
        down = by == x && !down;
        by = x;
        rows = sorted(widget.items, by, down);
        anchor = cursor = null;
      });

  void range(int to) {
    final from = anchor ?? to;
    final (a, b) = from < to ? (from, to) : (to, from);
    cursor = to;
    widget.onChosen({for (var i = a; i <= b; i++) rows[i].id});
  }

  void toggle(int i) {
    anchor = cursor = i;
    final s = {...widget.chosen};
    if (!s.remove(rows[i].id)) s.add(rows[i].id);
    widget.onChosen(s);
  }

  void only(int i) {
    anchor = cursor = i;
    widget.onChosen({rows[i].id});
  }

  void tap(int i) {
    focus.requestFocus();
    if (phone) {
      final x = rows[i];
      final opens = widget.chosen.isEmpty && (x.dir || (widget.opens?.call(x) ?? false));
      return opens ? widget.onOpen(x) : toggle(i);
    }
    final keys = HardwareKeyboard.instance;
    if (keys.isShiftPressed) return range(i);
    if (keys.isControlPressed || keys.isMetaPressed) return toggle(i);
    final now = DateTime.now();
    final twice = lastId == rows[i].id && now.difference(lastTap) < const Duration(milliseconds: 500);
    lastId = twice ? null : rows[i].id;
    lastTap = now;
    only(i);
    if (twice) widget.onOpen(rows[i]);
  }

  KeyEventResult key(FocusNode _, KeyEvent e) {
    if (e is KeyUpEvent) return KeyEventResult.ignored;
    final keys = HardwareKeyboard.instance;
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.backspace && widget.onUp != null) {
      widget.onUp!();
    } else if (rows.isEmpty) {
      return KeyEventResult.ignored;
    } else if (k == LogicalKeyboardKey.keyA && (keys.isControlPressed || keys.isMetaPressed)) {
      widget.onChosen({for (final x in rows) x.id});
    } else if (k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.numpadEnter) {
      if (cursor == null) return KeyEventResult.ignored;
      widget.onOpen(rows[cursor!]);
    } else {
      final row = rowHeight(context);
      final page = scroll.hasClients ? (scroll.position.viewportDimension / row).floor() : 10;
      final at = cursor;
      final to = switch (k) {
        LogicalKeyboardKey.arrowDown => at == null ? 0 : at + 1,
        LogicalKeyboardKey.arrowUp => at == null ? 0 : at - 1,
        LogicalKeyboardKey.pageDown => (at ?? 0) + page,
        LogicalKeyboardKey.pageUp => (at ?? 0) - page,
        LogicalKeyboardKey.home => 0,
        LogicalKeyboardKey.end => rows.length - 1,
        _ => null,
      };
      if (to == null) return KeyEventResult.ignored;
      final i = to.clamp(0, rows.length - 1);
      keys.isShiftPressed ? range(i) : only(i);
      if (scroll.hasClients) {
        final p = scroll.position;
        final top = i * row;
        if (top < p.pixels) {
          scroll.jumpTo(top);
        } else if (top + row > p.pixels + p.viewportDimension) {
          scroll.jumpTo(top + row - p.viewportDimension);
        }
      }
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final cs = Theme.of(context).colorScheme;
        final row = rowHeight(context);
        final kinds = !phone && box.maxWidth >= 640, times = widget.times && (phone || box.maxWidth >= 520);
        final all = rows.isNotEmpty && widget.chosen.length >= rows.length;
        Widget head(SortBy x, String label, {double? width, bool right = false}) {
          final w = Semantics(
            button: true,
            child: InkWell(
              onTap: () => sort(x),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(mainAxisAlignment: right ? MainAxisAlignment.end : MainAxisAlignment.start, children: [
                  Flexible(
                    child: Text(label,
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: cs.onSurfaceVariant)),
                  ),
                  if (by == x) Icon(down ? Icons.arrow_drop_down : Icons.arrow_drop_up, size: 20, color: cs.primary),
                ]),
              ),
            ),
          );
          return width == null ? Expanded(child: w) : SizedBox(width: width, child: w);
        }

        Widget cell(String text, double width, {bool right = false}) => SizedBox(
              width: width,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: right ? TextAlign.end : TextAlign.start,
                    style: TextStyle(fontSize: 13.5, color: cs.onSurfaceVariant)),
              ),
            );

        return Column(children: [
          Container(
            height: headHeight,
            color: cs.surfaceContainerLow,
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SizedBox(
                width: 48,
                child: Checkbox(
                  value: all ? true : (widget.chosen.isEmpty ? false : null),
                  tristate: true,
                  semanticLabel: t('chooseAll'),
                  onChanged: rows.isEmpty ? null : (_) => widget.onChosen(all ? {} : {for (final x in rows) x.id}),
                ),
              ),
              head(SortBy.name, t('name')),
              head(SortBy.size, t('fileSize'), width: phone ? 84 : 110, right: true),
              if (kinds) head(SortBy.kind, t('kind'), width: 140),
              if (times) head(SortBy.time, t('changed'), width: phone ? 112 : 170),
            ]),
          ),
          const Divider(),
          Expanded(
            child: Focus(
              focusNode: focus,
              autofocus: widget.autofocus,
              onKeyEvent: key,
              child: rows.isEmpty
                  ? Center(child: Text(widget.empty, style: TextStyle(color: cs.onSurfaceVariant)))
                  : Scrollbar(
                      controller: scroll,
                      child: ListView.builder(
                        controller: scroll,
                        itemExtent: row,
                        itemCount: rows.length,
                        itemBuilder: (context, i) {
                          final x = rows[i];
                          final on = widget.chosen.contains(x.id);
                          return Semantics(
                            selected: on,
                            child: Material(
                              color: on ? cs.primaryContainer : Colors.transparent,
                              child: InkWell(
                                canRequestFocus: false,
                                onTap: () => tap(i),
                                onLongPress: phone ? () => toggle(i) : null,
                                onSecondaryTapUp: widget.onMenu == null
                                    ? null
                                    : (d) {
                                        focus.requestFocus();
                                        if (!on) only(i);
                                        widget.onMenu!(x, d.globalPosition);
                                      },
                                child: Row(children: [
                                  SizedBox(width: 48, child: ExcludeFocus(child: Checkbox(value: on, onChanged: (_) => toggle(i)))),
                                  const SizedBox(width: 8),
                                  FileIcon(name: x.name, dir: x.dir),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                                      Text(x.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: on ? cs.onPrimaryContainer : null)),
                                      if (phone && (x.size != null || times && x.time != null))
                                        Text([if (x.size != null) bytes(x.size!), if (times && x.time != null) when(x.time!)].join(' · '),
                                            maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant)),
                                    ]),
                                  ),
                                  if (phone) const SizedBox(width: 8) else cell(x.size == null ? '' : bytes(x.size!), 110, right: true),
                                  if (kinds) cell(kindOf(x), 140),
                                  if (times && !phone) cell(x.time == null ? '' : when(x.time!), 170),
                                ]),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
            ),
          ),
        ]);
      });
}
