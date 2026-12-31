import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'logic.dart';
import 'kinds.dart';
import 'look.dart';
import 'picker.dart';
import 'store.dart';

const _energyWords = ['Easy', 'Some effort', 'Needs energy'];

const _installed = 'Installed';

class MyGamesScreen extends StatefulWidget {
  const MyGamesScreen(this.store, {super.key});
  final Store store;
  @override
  State<MyGamesScreen> createState() => _MyGamesScreenState();
}

class _MyGamesScreenState extends State<MyGamesScreen> {
  String tab = Tag.playing;
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final s = widget.store;
    final tabs = [_installed, ...allTags(s)];
    final shown = tabs.contains(tab) ? tab : Tag.playing;
    List<MyGame> under(String x) => s.mine.where((g) => x == _installed ? g.installed : g.tag == x).toList();
    final list = under(shown);
    return SafeArea(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 8, 4),
          child: Row(children: [
            Expanded(child: Text('My games', style: t.headlineMedium)),
            IconButton(tooltip: 'Add games', icon: const Icon(Icons.add), onPressed: () => addGames(context, s, shown == _installed ? Tag.backlog : shown, installed: shown == _installed)),
            IconButton(tooltip: 'Settings', icon: const Icon(Icons.tune), onPressed: () => showSettings(context, s)),
          ]),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
          child: Row(spacing: 8, children: [for (final x in tabs) ChoiceChip(label: Text(x), selected: x == shown, showCheckmark: false, onSelected: (_) => setState(() => tab = x))]),
        ),
        if (list.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(20, 4, 20, 4), child: Text(list.length == 1 ? '1 game' : '${list.length} games', style: t.bodyMedium!.copyWith(color: Shade.soft))),
        Expanded(
          child: list.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(shown == _installed ? 'Tap a game and switch on "Installed on my PS5", so Tonight knows what you can play right now.' : 'Nothing here yet. Tap + to add games, or tap a game to move it here.', style: t.bodyLarge))
              : ListView.builder(
                  padding: const EdgeInsets.only(bottom: 20),
                  itemCount: list.length,
                  itemBuilder: (_, i) {
                    final g = list[i];
                    final f = s.factsOf(g);
                    final line = [
                      if (shown == _installed) g.tag else if (g.installed) 'Installed',
                      if (f != null && f.hours > 0 && g.tag != Tag.dropped && !f.onlineOnly && f.tags.take(8).every((x) => x != 'Multiplayer' && x != 'Free to Play')) 'about ${f.hours} hours',
                      if (g.feel != null) g.feel!.label.toLowerCase(),
                    ].join(', ');
                    return InkWell(
                      onTap: () => editGame(context, s, g),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                        child: Row(children: [
                          Cover(s.covers(norm(g.name)), g.name, width: 76, height: 76),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(g.name, style: t.titleMedium),
                              if (line.isNotEmpty) Text(line[0].toUpperCase() + line.substring(1), style: t.bodyMedium!.copyWith(color: Shade.soft)),
                              if (g.note.isNotEmpty) Text(g.note, maxLines: 2, overflow: TextOverflow.ellipsis, style: t.bodyMedium),
                            ]),
                          ),
                        ]),
                      ),
                    );
                  }),
        ),
      ]),
    );
  }
}

List<String> allTags(Store s) => {...Tag.all, for (final g in s.mine) g.tag}.toList();

Future<String?> _ask(BuildContext context, String title, String label, {int lines = 1, String action = 'Add'}) async {
  var text = '';
  final out = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
            scrollable: true,
            backgroundColor: Shade.raised,
            title: Text(title),
            content: TextField(autofocus: true, maxLines: lines, onChanged: (v) => text = v, decoration: InputDecoration(labelText: label)),
            actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(c, text.trim()), child: Text(action))],
          ));
  return out == null || out.isEmpty ? null : out;
}

void editGame(BuildContext context, Store store, MyGame g) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final t = Theme.of(context).textTheme;
          Widget head(String s) => Padding(padding: const EdgeInsets.only(top: 18, bottom: 6), child: Text(s, style: t.titleMedium));
          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(24, 0, 24, 28 + MediaQuery.viewInsetsOf(context).bottom),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Cover(store.covers(norm(g.name)), g.name, width: 64, height: 64),
                const SizedBox(width: 14),
                Expanded(child: Text(g.name, style: t.titleLarge)),
              ]),
              head('Where does it belong?'),
              Wrap(spacing: 8, children: [
                for (final x in allTags(store))
                  ChoiceChip(
                      label: Text(x),
                      selected: g.tag == x,
                      showCheckmark: false,
                      onSelected: (_) {
                        g.tag = x;
                        store.save();
                      }),
                ActionChip(
                    label: const Text('New tag'),
                    avatar: const Icon(Icons.add, size: 18),
                    onPressed: () async {
                      final x = await _ask(context, 'New tag', 'Tag name');
                      if (x == null) return;
                      g.tag = x;
                      store.save();
                    }),
              ]),
              if (g.tag != Tag.backlog) ...[
                head('How was it?'),
                Wrap(spacing: 8, children: [
                  for (final x in Feel.values)
                    ChoiceChip(
                        label: Text(x.label),
                        selected: g.feel == x,
                        showCheckmark: false,
                        onSelected: (on) {
                          g.feel = on ? x : null;
                          store.save();
                        }),
                ]),
              ],
              head('How much energy does it take?'),
              Wrap(spacing: 8, children: [
                for (final (i, w) in _energyWords.indexed)
                  ChoiceChip(
                      label: Text(w),
                      selected: effortOf(g, store.factsOf(g)) == i,
                      showCheckmark: false,
                      onSelected: (_) {
                        g.effort = i;
                        store.save();
                      }),
              ]),
              SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Installed on my PS5'),
                  value: g.installed,
                  onChanged: (v) {
                    g.installed = v;
                    store.save();
                  }),
              SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Only suggest it now and then'),
                  value: g.last,
                  onChanged: (v) {
                    g.last = v;
                    store.save();
                  }),
              TextFormField(
                  initialValue: g.note,
                  minLines: 1,
                  maxLines: 4,
                  decoration: const InputDecoration(labelText: 'Note to yourself (optional)', hintText: 'Where you were, what you were loving'),
                  onChanged: (v) {
                    g.note = v.trim();
                    store.save();
                  }),
              const SizedBox(height: 16),
              OutlinedButton(
                  onPressed: () {
                    store.mine.remove(g);
                    store.save();
                    Navigator.pop(context);
                  },
                  child: const Text('Remove from my games')),
            ]),
          );
        },
      ),
    );

void showSettings(BuildContext context, Store store) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final t = Theme.of(context).textTheme;
          final p = store.prefs;
          void say(String s) {
            Navigator.pop(context);
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));
          }

          Widget number(String label, String start, String helper, void Function(double?) set, {Key? key}) => Padding(
              key: key,
              padding: const EdgeInsets.only(top: 12),
              child: TextFormField(
                  initialValue: start,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: label, helperText: helper, helperMaxLines: 3),
                  onChanged: (v) {
                    final n = double.tryParse(v.trim());
                    if (v.trim().isNotEmpty && (n == null || n < 0)) return;
                    set(n);
                    store.save();
                  }));
          final others = [for (final s in p.stores.skip(1)) shops[s]!.name];
          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(24, 0, 24, 28 + MediaQuery.viewInsetsOf(context).bottom),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Settings', style: t.titleLarge),
              const SizedBox(height: 18),
              StoreAndBudget(store),
              number('Most for a game I am watching (${p.shop.before}${p.shop.after})'.replaceAll('( ', '('), plainNumber(p.wantLimit), 'Leave empty to use the budget above. You hear about every sale on a watched game either way.', (n) => store.prefs = store.prefs.copy(wantLimit: () => n), key: ValueKey(p.main)),
              Padding(padding: const EdgeInsets.only(top: 18, bottom: 6), child: Text('I also have an account in', style: t.titleMedium)),
              Wrap(spacing: 8, children: [
                for (final e in shops.entries)
                  if (e.key != p.main)
                    FilterChip(
                        label: Text(e.value.name),
                        selected: p.stores.contains(e.key),
                        showCheckmark: false,
                        onSelected: (on) {
                          store.prefs = p.copy(stores: [...p.stores.where((s) => s != e.key), if (on) e.key]);
                          store.save();
                          store.refresh();
                        }),
              ]),
              if (others.isNotEmpty)
                number('Extra cost of buying in ${others.join(' or ')}, in percent', plainNumber(p.extra), 'What gift cards and fees add. Until you fill this in, verdicts use the ${p.shop.name} price.', (n) => store.prefs = store.prefs.copy(extra: () => n)),
              const SizedBox(height: 16),
              ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('Kinds of games', style: t.titleMedium),
                  subtitle: Text(kindsSummary(p)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => KindsScreen(store)))),
              const SizedBox(height: 22),
              Text('Backup', style: t.titleMedium),
              Text('Your tags live only on this phone. Copy a backup and paste it somewhere safe, like a message to yourself.', style: t.bodyMedium!.copyWith(color: Shade.soft)),
              const SizedBox(height: 10),
              Wrap(spacing: 10, runSpacing: 10, children: [
                FilledButton(
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: store.export()));
                      if (context.mounted) say('Backup copied');
                    },
                    child: const Text('Copy backup')),
                OutlinedButton(
                    onPressed: () async {
                      final text = await _ask(context, 'Restore a backup', 'Paste it here. This replaces your current tags.', lines: 4, action: 'Restore');
                      if (text == null) return;
                      final ok = await store.import(text);
                      if (context.mounted) say(ok ? 'Backup restored' : 'That is not a Tonight backup. Nothing was changed.');
                    },
                    child: const Text('Restore backup')),
                if (store.dismissed.isNotEmpty)
                  OutlinedButton(
                      onPressed: () {
                        store.dismissed.clear();
                        store.save();
                      },
                      child: Text('Bring back ${store.dismissed.length} hidden games')),
              ]),
            ]),
          );
        },
      ),
    );
