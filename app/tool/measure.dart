// How good are the picks? Hide each game a player likes, then see how high it ranks among all the loved games.
// dart run tool/measure.dart games.json backup.json [names]
import 'dart:convert';
import 'dart:io';

import '../lib/logic.dart';

// Made-up players, to be sure it works for other tastes than the owner's.
const people = {
  'anime': ['Persona 5 Royal', 'NieR:Automata', 'Tales of Arise', 'Dragon Ball FighterZ', 'Final Fantasy VII Remake Intergrade', 'Code Vein', 'Scarlet Nexus', 'Yakuza: Like a Dragon'],
  'cosy': ['Stardew Valley', 'Spiritfarer', 'Unpacking', 'A Short Hike', 'Slime Rancher', 'PowerWash Simulator', 'Moonlighter', 'Dave the Diver'],
  'horror': ['Resident Evil 4', 'Dead Space', 'Outlast', 'The Evil Within', 'Alan Wake 2', 'Little Nightmares II', 'SOMA', 'Resident Evil Village'],
  'couch co-op': ['It Takes Two', 'Overcooked! 2', 'A Way Out', 'Unravel Two', 'Moving Out', 'Cuphead', 'Lovers in a Dangerous Spacetime', 'Human: Fall Flat'],
  'souls': ['DARK SOULS III', 'Sekiro: Shadows Die Twice', 'Lies of P', 'Nioh 2', 'Elden Ring', 'Mortal Shell', 'Bloodborne', 'Salt and Sanctuary'],
  'roguelike': ['Hades', 'Dead Cells', 'Slay the Spire', 'Balatro', 'Enter the Gungeon', 'Vampire Survivors', 'Returnal', 'Cult of the Lamb'],
};

void main(List<String> a) {
  final raw = (jsonDecode(File(a[0]).readAsStringSync()) as Map<String, dynamic>)['games'] as List;
  final games = {for (final g in raw) if ((g as Map)['f'] != null) g['k'] as String: Game.fromJson(g as Map<String, dynamic>)};
  final facts = {for (final g in games.values) g.k: g.facts!};
  final mine = [for (final g in (jsonDecode(File(a[1]).readAsStringSync()) as Map)['mine'] as List) MyGame.fromJson(g as Map<String, dynamic>)];
  final players = {'owner': mine, for (final e in people.entries) e.key: [for (final n in e.value) MyGame(n, Tag.finished)]};
  stdout.writeln('${facts.length} games with facts, ${facts.values.where(loved).length} loved');
  for (final MapEntry(key: who, value: list) in players.entries) {
    final signals = [for (final g in list) if (facts[norm(g.name)] case final f?) (k: norm(g.name), name: g.name, how: g.how, weight: g.weight, facts: f)];
    final have = {for (final s in signals) s.k};
    final held = signals.where((s) => s.weight >= 1).toList();
    var (now, top) = (0.0, 0);
    for (final h in held) {
      final rest = [for (final s in signals) if (s.k != h.k) s];
      final taste = Taste.learn(rest, facts);
      double score(String k) => standing(taste.match(facts[k]!, k), facts[k]!);
      final rivals = [for (final k in facts.keys) if (!have.contains(k) && loved(facts[k]!)) k];
      final mine = score(h.k);
      final ahead = rivals.where((k) => score(k) > mine).length;
      now += 1 - ahead / rivals.length;
      if (ahead < 50) top++;
    }
    final n = held.length;
    stdout.writeln('${who.padRight(12)} $n hidden | better than ${(100 * now / n).round()}% of loved games | in the top 50: $top');
    if (a.length > 2) {
      final taste = Taste.learn(signals, facts);
      final sorted = [for (final g in games.values) if (!have.contains(g.k)) (g, judge(g, taste: taste, owned: have, wants: const {}, prefs: const Prefs(), rates: const {}))].where((e) => e.$2.call != Call.skip).toList()..sort((a, b) => b.$2.score.compareTo(a.$2.score));
      stdout.writeln('   ${varied(sorted, taste, 14).map((e) => e.$1.name).join(' | ')}');
    }
  }
}
