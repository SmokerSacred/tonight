import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'kinds.dart';
import 'logic.dart';
import 'look.dart';
import 'store.dart';

/// Covers to tap, the best known first, with a search over every game. Tapped games are handed back.
class GamePicker extends StatefulWidget {
  const GamePicker(this.store, {required this.action, required this.onDone, this.header, this.chosen, this.canSkip = false, super.key});
  final Store store;

  /// The button's words for how many are chosen.
  final String Function(int) action;
  final void Function(List<String>) onDone;
  final Widget? header;

  /// Where to keep the tapped games, by key, when they must outlive this screen.
  final Map<String, String>? chosen;
  final bool canSkip;
  @override
  State<GamePicker> createState() => _GamePickerState();
}

class _GamePickerState extends State<GamePicker> {
  final box = TextEditingController();
  late final chosen = widget.chosen ?? {};
  List<Game>? _known;
  List<Game>? _from;

  /// Tick every game named in what was copied. They can be unticked one by one after.
  Future<void> _paste() async {
    final go = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
              title: const Text('Add a whole list'),
              content: const Text('Copy a list of games from anywhere: a note, a message, or your trophy page on a site like PSNProfiles (open it in your browser, select all, copy). Then tap Paste.\n\nTonight never needs your password.'),
              actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Paste'))],
            ));
    if (go != true) return;
    final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text ?? '';
    if (!mounted) return;
    final (:found, :missed) = gamesIn(text, widget.store.byKey);
    final have = widget.store.owned, fresh = {for (final e in found.entries) if (!have.contains(e.key)) e.key: e.value};
    setState(() => chosen.addAll(fresh));
    final words = found.isEmpty
        ? 'No games found in what you copied.'
        : fresh.isEmpty
            ? 'You already have all of those.'
            : 'Ticked ${fresh.length} ${fresh.length == 1 ? 'game' : 'games'}. Remove any that are wrong.${missed > 0 && missed <= found.length ? ' $missed not recognised, so search for ${missed == 1 ? 'that one' : 'those'}.' : ''}';
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(words)));
  }

  @override
  void dispose() {
    box.dispose();
    super.dispose();
  }

  /// Most played first, one of each series on the first screen so there is something for everyone.
  List<Game> get known {
    if (_known != null && identical(_from, widget.store.games)) return _known!;
    _from = widget.store.games;
    num fame(Game g) => g.facts == null ? -1 : g.facts!.starred * 3 + g.facts!.n;
    final all = widget.store.games.where((g) => g.img != null).toList()..sort((a, b) => fame(b).compareTo(fame(a)));
    final series = <String>{};
    final (first, rest) = (<Game>[], <Game>[]);
    for (final g in all) {
      (series.add(seriesOf(g.k)) ? first : rest).add(g);
    }
    return _known = [...first, ...rest];
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final q = norm(box.text), typed = box.text.trim(), have = widget.store.owned;
    final shown = (typed.isEmpty ? known : matching(typed, known)).where((g) => !have.contains(g.k)).take(typed.isEmpty ? 90 : 30).toList();
    void flip(String k, String name) => setState(() => chosen.remove(k) == null ? chosen[k] = name : null);
    return Column(children: [
      Expanded(
        child: CustomScrollView(slivers: [
          // While typing, the results need the room.
          if (widget.header != null) SliverToBoxAdapter(child: Offstage(offstage: typed.isNotEmpty, child: widget.header)),
          if (widget.header == null || typed.isNotEmpty) const SliverToBoxAdapter(child: SizedBox(height: 20)),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            sliver: SliverToBoxAdapter(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                TextField(
                    controller: box,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                        hintText: 'Search for a game',
                        prefixIcon: const Icon(Icons.search),
                        border: const OutlineInputBorder(),
                        suffixIcon: typed.isEmpty ? null : IconButton(tooltip: 'Clear', icon: const Icon(Icons.close), onPressed: () => setState(box.clear)))),
                if (typed.isNotEmpty && !shown.any((g) => g.k == q) && !have.contains(q) && !chosen.containsKey(q))
                  Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                          onPressed: () {
                            flip(q, typed);
                            box.clear();
                          },
                          child: Text('Add "$typed" as typed'))),
                if (typed.isEmpty) Align(alignment: Alignment.centerLeft, child: TextButton.icon(onPressed: _paste, icon: const Icon(Icons.content_paste, size: 20), label: const Text('Paste a list'))),
                if (chosen.isNotEmpty)
                  Padding(padding: const EdgeInsets.only(top: 12), child: Wrap(spacing: 8, children: [for (final e in chosen.entries) InputChip(label: Text(e.value), onDeleted: () => flip(e.key, e.value), deleteButtonTooltipMessage: 'Remove')])),
                if (widget.store.games.isEmpty)
                  Padding(padding: const EdgeInsets.all(30), child: Center(child: widget.store.loading ? const CircularProgressIndicator() : Text(widget.store.problem ?? 'No games loaded yet.', style: t.bodyLarge))),
              ]),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            sliver: SliverGrid.builder(
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 120, mainAxisSpacing: 10, crossAxisSpacing: 10),
                itemCount: shown.length,
                itemBuilder: (_, i) {
                  final g = shown[i], on = chosen.containsKey(g.k);
                  return Semantics(
                    button: true,
                    selected: on,
                    label: g.name,
                    child: InkWell(
                      onTap: () => flip(g.k, g.name),
                      child: Stack(fit: StackFit.expand, children: [
                        Cover(widget.store.covers(g.k), g.name),
                        if (on)
                          DecoratedBox(
                              decoration: BoxDecoration(borderRadius: BorderRadius.circular(6), color: const Color(0x9910201B), border: Border.all(color: Shade.lamp, width: 3)),
                              child: const Icon(Icons.check, color: Shade.lamp, size: 40)),
                      ]),
                    ),
                  );
                }),
          ),
        ]),
      ),
      Container(
        color: Shade.raised,
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
        child: FilledButton(onPressed: chosen.isEmpty && !widget.canSkip ? null : () => widget.onDone(chosen.values.toList()), child: Text(widget.action(chosen.length))),
      ),
    ]);
  }
}

void addGames(BuildContext context, Store store, String tag, {bool installed = false}) => Navigator.push(
    context,
    MaterialPageRoute<void>(
        builder: (c) => Scaffold(
              appBar: AppBar(title: Text('Add to ${installed ? 'Installed' : tag}'), backgroundColor: Shade.room),
              body: ListenableBuilder(
                listenable: store,
                builder: (_, _) => GamePicker(store, action: (n) => n == 0 ? 'Tap the games to add' : 'Add $n ${n == 1 ? 'game' : 'games'}', onDone: (names) {
                  store.addNamed(names, tag, installed: installed);
                  Navigator.pop(c);
                }),
              ),
            )));

/// First open, for anyone new: the store, then the games they play, own and loved. Any step can be skipped, but one game is needed to start.
class Welcome extends StatefulWidget {
  const Welcome(this.store, {super.key});
  final Store store;
  @override
  State<Welcome> createState() => _WelcomeState();
}

class _WelcomeState extends State<Welcome> {
  static const steps = [
    ('What are you playing now?', 'Tonight picks from these when you sit down to play.'),
    ('What is waiting in your backlog?', 'Games you have but have not started or finished. Tonight can pick these too.'),
    ('Which games did you love?', 'Any you ever played, even ones you already tapped. Suggestions lean on these the most.'),
  ];
  final playing = <String, String>{}, backlog = <String, String>{}, loved = <String, String>{};
  int step = 0;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final last = step == steps.length;
    final (title, text) = step == 0 ? ('Where do you buy your games?', 'Prices and deals come from this store. A budget is optional, and you can change both later.') : steps[step - 1];
    final top = Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          if (step > 0) IconButton(tooltip: 'Back', icon: const Icon(Icons.arrow_back), onPressed: () => setState(() => step--)),
          Expanded(child: LinearProgressIndicator(value: (step + 1) / (steps.length + 1), semanticsLabel: 'Step ${step + 1} of ${steps.length + 1}')),
        ]),
        const SizedBox(height: 20),
        Text(title, style: t.displaySmall!.copyWith(fontWeight: FontWeight.w800, height: 1.05)),
        const SizedBox(height: 12),
        Text(text, style: t.bodyLarge!.copyWith(height: 1.4)),
      ]),
    );
    return PopScope(
      canPop: step == 0,
      onPopInvokedWithResult: (gone, _) => gone ? null : setState(() => step--),
      child: SafeArea(
        child: step == 0
            ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Expanded(
                  child: ListView(children: [
                    top,
                    Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: StoreAndBudget(widget.store)),
                    Align(
                        alignment: Alignment.centerLeft,
                        child: Padding(
                            padding: const EdgeInsets.all(8),
                            child: TextButton(onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => KindsScreen(widget.store))), child: const Text('Choose kinds of games (optional)')))),
                  ]),
                ),
                Padding(padding: const EdgeInsets.fromLTRB(20, 10, 20, 10), child: FilledButton(onPressed: () => setState(() => step++), child: const Text('Next'))),
              ])
            : GamePicker(
                widget.store,
                key: ValueKey(step),
                chosen: [playing, backlog, loved][step - 1],
                canSkip: !last || playing.isNotEmpty || backlog.isNotEmpty,
                header: top,
                action: (n) => !last
                    ? (n == 0 ? 'Skip' : 'Next ($n picked)')
                    : playing.isEmpty && backlog.isEmpty && n == 0
                        ? 'Pick at least one game to start'
                        : 'Show me what to play',
                onDone: (_) => last ? widget.store.begin(playing, backlog, loved) : setState(() => step++),
              ),
      ),
    );
  }
}

/// The two things everyone has to choose: which PlayStation store, and the most to pay for a game.
class StoreAndBudget extends StatelessWidget {
  const StoreAndBudget(this.store, {super.key});
  final Store store;
  @override
  Widget build(BuildContext context) {
    final p = store.prefs;
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(
        flex: 3,
        child: DropdownButtonFormField<String>(
            initialValue: p.main,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Your PlayStation store', border: OutlineInputBorder()),
            items: [for (final e in shops.entries) DropdownMenuItem(value: e.key, child: Text(e.value.name, overflow: TextOverflow.ellipsis))],
            onChanged: (s) => s == null || s == p.main ? null : store.moveTo(s)),
      ),
      const SizedBox(width: 12),
      Expanded(
        flex: 2,
        child: TextFormField(
            key: ValueKey((p.main, store.loading)),
            initialValue: plainNumber(p.limit),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: 'Most per game', hintText: 'No limit', floatingLabelBehavior: FloatingLabelBehavior.always, prefixText: p.limit == null ? null : p.shop.before, suffixText: p.limit == null ? null : p.shop.after, border: const OutlineInputBorder()),
            onChanged: (v) {
              final n = double.tryParse(v.trim());
              if (v.trim().isNotEmpty && (n == null || n <= 0)) return;
              store.prefs = store.prefs.copy(limit: () => n);
              store.save();
            }),
      ),
    ]);
  }
}

String plainNumber(double? d) => d == null ? '' : d.toStringAsFixed(d == d.roundToDouble() ? 0 : 2);
