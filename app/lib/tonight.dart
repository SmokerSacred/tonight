import 'package:flutter/material.dart';

import 'logic.dart';
import 'look.dart';
import 'my_games.dart';
import 'picker.dart';
import 'store.dart';

class TonightScreen extends StatefulWidget {
  const TonightScreen(this.store, {super.key});
  final Store store;
  @override
  State<TonightScreen> createState() => _TonightScreenState();
}

class _TonightScreenState extends State<TonightScreen> {
  int seed = DateTime.now().millisecondsSinceEpoch;
  (Energy, int, int)? _for;
  ({MyGame? play, MyGame? install}) _pick = (play: null, install: null);

  /// Keep the same pick on screen until the energy, the button or the games change.
  void _choose() {
    final s = widget.store;
    final state = Object.hashAll([for (final g in s.mine) Object.hash(g.name, g.tag, g.installed, g.effort, g.last)]);
    if (_for == (s.energy, seed, state)) return;
    _for = (s.energy, seed, state);
    _pick = pickTonight(s.energy, s.mine, s.factsOf, s.taste, seed);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    if (s.mine.isEmpty) return Welcome(s);
    _choose();
    final t = Theme.of(context).textTheme;
    final (:play, :install) = _pick;
    final main = play ?? install;
    final other = play == null ? null : install;
    return Column(children: [
      Expanded(
        child: main == null
            ? Center(
                child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Text('Nothing you have fits that energy. Put a few games in Playing or Backlog, or try another energy.', style: t.titleMedium, textAlign: TextAlign.center)))
            : LayoutBuilder(
                builder: (context, box) => SingleChildScrollView(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    SizedBox(
                      height: box.maxHeight * 0.64,
                      child: Stack(fit: StackFit.expand, children: [
                        AnimatedSwitcher(
                          duration: Duration(milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 350),
                          child: Cover(s.covers(norm(main.name), large: true), main.name, radius: 0, key: ValueKey(main.name)),
                        ),
                        const DecoratedBox(
                            decoration: BoxDecoration(
                                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0, 0.18, 0.45, 1], colors: [Color(0x9910201B), Color(0x0010201B), Color(0x0010201B), Shade.room]))),
                        Positioned(
                          left: 24,
                          right: 24,
                          bottom: 0,
                          child: Text(main.name, maxLines: 3, overflow: TextOverflow.ellipsis, style: t.displaySmall!.copyWith(fontWeight: FontWeight.w800, height: 1.02)),
                        ),
                      ]),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 10, 24, 20),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(
                            '${play == null ? 'Nothing installed fits, so install this one. ' : main.tag == Tag.playing ? 'You are already into it. ' : 'From your backlog, and it is installed. '}'
                            '${sessions[effortOf(main, s.factsOf(main))]}',
                            style: t.bodyLarge!.copyWith(height: 1.4)),
                        if (main.note.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text('Your note: ${main.note}', style: t.bodyLarge!.copyWith(color: Shade.lamp))),
                        const SizedBox(height: 16),
                        Row(children: [
                          FilledButton.icon(onPressed: () => setState(() => seed++), icon: const Icon(Icons.shuffle, size: 20), label: const Text('Something else')),
                          const SizedBox(width: 10),
                          OutlinedButton(onPressed: () => editGame(context, s, main), child: const Text('Edit')),
                        ]),
                        if (other != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 22),
                            child: InkWell(
                              onTap: () => editGame(context, s, other),
                              child: Row(children: [
                                Cover(s.covers(norm(other.name)), other.name, width: 56, height: 56),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Text('Worth installing for a night like this', style: t.bodyMedium!.copyWith(color: Shade.soft)),
                                    Text(other.name, style: t.titleMedium),
                                  ]),
                                ),
                              ]),
                            ),
                          ),
                      ]),
                    ),
                  ]),
                ),
              ),
      ),
      Container(
        color: Shade.raised,
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
        child: Row(children: [
          Text('Energy', style: t.titleMedium),
          const SizedBox(width: 14),
          Expanded(
            child: SegmentedButton<Energy>(
              showSelectedIcon: false,
              segments: [for (final e in Energy.values) ButtonSegment(value: e, label: Text(e.label, maxLines: 1, softWrap: false))],
              selected: {s.energy},
              onSelectionChanged: (e) {
                seed++;
                s.setEnergy(e.first);
              },
            ),
          ),
        ]),
      ),
    ]);
  }
}
