import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'logic.dart';
import 'sony.dart';

/// This version's number, kept in step with pubspec.yaml by a test.
const build = 10;
const pageUrl = 'https://github.com/SmokerSacred/tonight';
const _latest = 'https://raw.githubusercontent.com/SmokerSacred/tonight/main/app/pubspec.yaml';
const dataUrl = 'https://raw.githubusercontent.com/SmokerSacred/tonight-prices/main';

/// What the phone has learned about a game itself: its name, cover, what kind of game it is, and live prices.
class Known {
  const Known(this.at, {this.name, this.img, this.facts, this.prices = const {}});
  final DateTime at;
  final String? name, img;
  final Facts? facts;
  final Map<String, Price> prices;

  /// The store's own square cover. Steam's can be missing for newer games.
  bool get goodCover => img?.contains('playstation') ?? false;
  Known copy({DateTime? at, String? name, String? img, Facts? facts, Map<String, Price>? prices}) =>
      Known(at ?? this.at, name: name ?? this.name, img: img ?? this.img, facts: facts ?? this.facts, prices: prices ?? this.prices);
  Map<String, dynamic> toJson() => {'at': at.toIso8601String(), 'name': name, 'img': img, 'f': facts?.toJson(), 'p': prices.map((s, p) => MapEntry(s, p.toJson()))};
  factory Known.fromJson(Map<String, dynamic> j) => Known(DateTime.parse(j['at'] as String),
      name: j['name'] as String?,
      img: j['img'] as String?,
      facts: Facts.fromJson(j['f'] as Map<String, dynamic>?),
      prices: (j['p'] as Map<String, dynamic>? ?? const {}).map((s, p) => MapEntry(s, Price.fromJson(p as Map<String, dynamic>))));
}

typedef Judged = (Game, Verdict);

/// Everything saved on the phone, plus the latest price list.
class Store extends ChangeNotifier {
  Store(this._disk);
  final SharedPreferences _disk;

  List<MyGame> mine = [];
  Set<String> wants = {}, dismissed = {}, notified = {};
  Prefs prefs = const Prefs();

  List<Game> games = [];
  DateTime? updated;
  Map<String, double> rates = {};
  bool loading = false, learning = false;
  Map<String, Known> library = {};
  Energy energy = Energy.okay;
  String? problem;

  /// A newer version of the app is out.
  bool newer = false;

  /// Where the downloaded lists are kept. They are only copies, so Android may clear them.
  static Directory cache = Directory('${Directory.systemTemp.path}/price-list');
  static File _file(String name) => File('${cache.path}/${name.replaceAll('/', '-')}');
  static String? _saved(String name) => _file(name).existsSync() ? _file(name).readAsStringSync() : null;
  Map<String, dynamic> _tags = {};
  DateTime? _checked;

  static Future<Store> open() async {
    final disk = await SharedPreferences.getInstance();
    await disk.reload(); // the daily check runs separately and may have written since
    final s = Store(disk);
    s.notified = {...?disk.getStringList('notified')};
    final saved = s._disk.getString('state');
    if (saved != null) s._read(jsonDecode(saved) as Map<String, dynamic>);
    final library = s._disk.getString('library');
    if (library != null) s.library = (jsonDecode(library) as Map<String, dynamic>).map((k, v) => MapEntry(k, Known.fromJson(v as Map<String, dynamic>)));
    s.energy = Energy.values.asNameMap()[s._disk.getString('energy')] ?? Energy.okay;
    for (final k in ['data', 'games', for (final r in shops.keys) 'prices-$r']) {
      if (disk.containsKey(k)) await disk.remove(k); // earlier versions kept the lists here, which made every save slow
    }
    try {
      if (_saved('games.json') case final about?) {
        s._use(_readData(about, {for (final r in s.prefs.stores) if (_saved('regions/$r.json') case final p?) r: p}));
        s._tags = jsonDecode(_saved('tags.json') ?? '{}') as Map<String, dynamic>;
      }
    } catch (_) {/* half written or cleared: it is downloaded again */}
    return s;
  }

  void _read(Map<String, dynamic> j) {
    // Parse everything before assigning, so a bad import changes nothing.
    final games = [for (final g in j['mine'] as List) MyGame.fromJson(g as Map<String, dynamic>)];
    Set<String> keys(String k) => {...List<String>.from(j[k] as List? ?? const [])};
    final (w, d, p) = (keys('wants'), keys('dismissed'), Prefs.fromJson(j['prefs'] as Map<String, dynamic>? ?? const {}));
    mine = games;
    wants = w;
    dismissed = d;
    prefs = p;
  }

  String export() => jsonEncode({
        'mine': [for (final g in mine) g.toJson()],
        'wants': [...wants],
        'dismissed': [...dismissed],
        'prefs': prefs.toJson(),
      });

  Future<void> save() async {
    notifyListeners();
    await _disk.setString('state', export());
  }

  /// False when the text is not a Tonight backup. Nothing changes in that case.
  Future<bool> import(String text) async {
    try {
      _read(jsonDecode(text) as Map<String, dynamic>);
    } catch (_) {
      return false;
    }
    await save();
    return true;
  }

  static ({List<Game> games, Map<String, String> updated, Map<String, double> rates}) _readData(String about, Map<String, String> stores) {
    final read = stores.map((r, body) => MapEntry(r, jsonDecode(body) as Map<String, dynamic>));
    final prices = <String, Map<String, Price>>{};
    read.forEach((r, j) => (j['prices'] as Map<String, dynamic>).forEach((k, p) => (prices[k] ??= {})[r] = Price.fromJson(p as Map<String, dynamic>)));
    final list = [for (final g in (jsonDecode(about) as Map<String, dynamic>)['games'] as List) Game.fromJson(g as Map<String, dynamic>, prices[(g as Map)['k']] ?? const {})];
    return (games: list, updated: read.map((r, j) => MapEntry(r, '${j['updated']}')), rates: {for (final e in read.entries) if (e.value['perDollar'] case final num x) e.key: x.toDouble()});
  }

  /// Off the screen's thread. On its own, because whatever is in scope here is sent along.
  static Future<({List<Game> games, Map<String, String> updated, Map<String, double> rates})> _readApart(String about, Map<String, String> stores) => Isolate.run(() => _readData(about, stores));

  void _use(({List<Game> games, Map<String, String> updated, Map<String, double> rates}) d) {
    games = d.games;
    updated = DateTime.tryParse('${d.updated[prefs.main]}');
    rates = d.rates;
  }

  /// Coming back to the app after a while.
  Future<void> refreshIfOld() async {
    if (!loading && (_checked == null || DateTime.now().difference(_checked!).inHours >= 3)) await refresh();
  }

  Future<void> refresh([http.Client? client]) async {
    loading = true;
    problem = null;
    super.notifyListeners(); // nothing to work out again yet
    try {
      final fresh = <String, String>{}, tags = {..._tags};
      // Only downloads what changed: the server is told which version is already here.
      Future<String> fetch(String path) async {
        final had = _tags[path] == null ? null : _saved(path);
        final r = await (client?.get ?? http.get)(Uri.parse('$dataUrl/$path'), headers: {if (had != null) 'if-none-match': _tags[path] as String}).timeout(const Duration(seconds: 40));
        if (r.statusCode == 304 && had != null) return had;
        if (r.statusCode != 200) throw http.ClientException('Status ${r.statusCode}');
        tags[path] = r.headers['etag'];
        return fresh[path] = utf8.decode(r.bodyBytes);
      }

      final stores = [...prefs.stores];
      final [about, ...prices] = await Future.wait([fetch('games.json'), for (final r in stores) fetch('regions/$r.json')]);
      if (fresh.isNotEmpty || games.isEmpty || stores.any((r) => rates[r] == null) || rates.length != stores.length) {
        final byStore = Map.fromIterables(stores, prices);
        _use(await _readApart(about, byStore));
        try {
          cache.createSync(recursive: true);
          if (_file('tags.json').existsSync()) _file('tags.json').deleteSync(); // so a half finished save is never trusted
          fresh.forEach((path, body) => _file(path).writeAsStringSync(body));
          _file('tags.json').writeAsStringSync(jsonEncode(tags));
          _tags = tags;
        } catch (_) {/* storage full: the prices are still on screen */}
        notifyListeners();
      }
      _checked = DateTime.now();
      if (await _checkWatched(client)) notifyListeners();
      try {
        final r = await (client?.get ?? http.get)(Uri.parse(_latest)).timeout(const Duration(seconds: 15));
        newer = (int.tryParse(RegExp(r'^version: .*\+(\d+)', multiLine: true).firstMatch(r.body)?[1] ?? '') ?? 0) > build;
      } catch (_) {/* asked again next time */}
    } catch (_) {
      problem = games.isEmpty ? 'Could not get prices. Check your internet, then pull down to try again.' : 'Could not get new prices. Showing the last ones saved.';
    }
    loading = false;
    super.notifyListeners();
  }

  /// Games they are keeping an eye on that the daily list has no price for: ask the store directly, at most once every 12 hours.
  Future<bool> _checkWatched(http.Client? client) async {
    final now = DateTime.now();
    var changed = false;
    for (final k in wants) {
      final had = library[k];
      final missing = [for (final r in prefs.stores) if (_listed[k]?.prices[r] == null) r];
      if (missing.isEmpty || had?.name == null || (had!.prices.isNotEmpty && now.difference(had.at).inHours < 12)) continue;
      try {
        final prices = <String, Price>{};
        for (final r in missing) {
          if ((await searchStore(had.name!, r, client: client)).where((g) => g.k == k).firstOrNull?.prices[r] case final p?) prices[r] = p;
        }
        library[k] = had.copy(at: now, prices: prices);
        changed = true;
      } catch (_) {
        break; // the store is not answering: keep what we had
      }
    }
    if (changed) await _saveLibrary();
    return changed;
  }

  Future<void> _saveLibrary() => _disk.setString('library', jsonEncode(library));

  Map<String, Game> get _listed => _list ??= {for (final g in games) g.k: g};
  Map<String, Game>? _list;

  void setEnergy(Energy e) {
    energy = e;
    _disk.setString('energy', e.name);
    super.notifyListeners(); // changes tonight's pick only
  }

  @override
  void notifyListeners() {
    _judged = null;
    _lookOut = null;
    _taste = null;
    _byKey = null;
    _list = null;
    super.notifyListeners();
  }

  // Worked out once, then kept until something changes.
  List<Judged>? _judged;
  Taste? _taste;
  Map<String, Game>? _byKey;

  /// Every known game, with what this phone found out itself filled in for the games it is watching.
  Map<String, Game> get byKey => _byKey ??= {
        ..._listed,
        for (final k in wants)
          if (library[k] case final x? when _listed[k] == null || x.prices.isNotEmpty)
            k: Game(k: k, name: _listed[k]?.name ?? x.name ?? k, img: _listed[k]?.img ?? x.img, about: _listed[k]?.about, free: _listed[k]?.free ?? false, facts: _listed[k]?.facts ?? x.facts, prices: {...x.prices, ...?_listed[k]?.prices}),
      };

  Facts? factsOf(MyGame g) => byKey[norm(g.name)]?.facts ?? library[norm(g.name)]?.facts;

  /// Covers to try, best first.
  List<String> covers(String k, {bool large = false}) {
    final seen = library[k], id = byKey[k]?.facts?.steam ?? seen?.facts?.steam;
    final art = byKey[k]?.img ?? (seen?.goodCover ?? false ? seen!.img : null);
    return [
      if (art != null) '$art?w=${large ? 1080 : 300}',
      if (id != null) 'https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/$id/library_600x900.jpg',
      if (seen?.img case final i? when i != art) i,
    ];
  }

  Taste get taste => _taste ??= Taste.learn([
        for (final g in mine)
          if (factsOf(g) case final f?) (k: norm(g.name), name: g.name, how: g.how, weight: g.weight, facts: f),
        // Keeping an eye on a game and tapping 'Not interested' teach it too.
        for (final (keys, weight) in [(wants, 0.8), (dismissed, -0.6)])
          for (final k in keys)
            if (byKey[k]?.facts ?? library[k]?.facts case final f?) (k: k, name: byKey[k]?.name ?? k, how: 'want', weight: weight, facts: f),
      ], {for (final g in games) g.k: ?g.facts}, more: {for (final e in prefs.wishes.entries) if (e.value == Wish.more) e.key});

  Set<String> get owned => {for (final g in mine) norm(g.name)};
  Verdict judgeOne(Game g) => judge(g, taste: taste, owned: owned, wants: wants, prefs: prefs, rates: rates);

  /// Every game not owned or dismissed, with its verdict, best first.
  List<Judged> judged() {
    if (_judged case final j?) return j;
    final (o, t, now) = (owned, taste, DateTime.now());
    return _judged = [
      for (final g in byKey.values)
        if ((g.prices.isNotEmpty || wants.contains(g.k)) && !o.contains(g.k) && !dismissed.contains(g.k)) (g, judge(g, taste: t, owned: o, wants: wants, prefs: prefs, rates: rates)),
    ]..sort(byAppeal(now.year * 1000 + now.month * 50 + now.day));
  }

  /// Games they asked to be told about.
  List<Judged> watched() => judged().where((e) => wants.contains(e.$1.k)).toList();

  /// The best matches, whether on sale or not.
  List<Judged> lookOut() => _lookOut ??= varied(judged().where((e) => e.$2.call != Call.skip && !wants.contains(e.$1.k)).toList(), taste, 30);
  List<Judged>? _lookOut;

  void addNamed(List<String> names, String tag, {bool installed = false, Feel? feel}) {
    final have = owned;
    for (final n in names) {
      if (have.add(norm(n))) mine.insert(0, MyGame(n, tag, installed: installed, feel: feel));
    }
    save();
    learn();
  }

  /// The first games of someone new, by key. A loved game they also play or own keeps that place.
  void begin(Map<String, String> playing, Map<String, String> backlog, Map<String, String> loved) {
    final have = owned;
    for (final (from, tag) in [(playing, Tag.playing), (backlog, Tag.backlog), (loved, Tag.finished)]) {
      for (final e in from.entries) {
        if (have.add(norm(e.value))) mine.add(MyGame(e.value, tag, installed: tag == Tag.playing, feel: loved.containsKey(e.key) ? Feel.loved : null));
      }
    }
    save();
    learn();
  }

  /// Change the main store. Budgets are turned into its money.
  Future<void> moveTo(String s, [http.Client? client]) async {
    final before = rates[prefs.main];
    prefs = prefs.copy(stores: [s, for (final x in prefs.stores) if (x != s && x != prefs.main) x]);
    await save();
    await refresh(client);
    final now = rates[s];
    double? turned(double? v) => v == null || before == null || now == null ? null : (v / before * now).roundToDouble();
    prefs = prefs.copy(limit: () => turned(prefs.limit), wantLimit: () => turned(prefs.wantLimit));
    await save();
  }

  /// Every kind of game in the list: the ones in this player's games first, then the rest, most common first.
  ({List<String> yours, List<String> others}) kinds() {
    final (all, own) = (<String, int>{}, <String, int>{});
    void count(Map<String, int> into, Facts? f) {
      for (final k in f?.kinds ?? const <String>{}) {
        into[k] = (into[k] ?? 0) + 1;
      }
    }

    for (final g in games) {
      count(all, g.facts);
    }
    for (final g in mine) {
      if (g.tag != Tag.dropped) count(own, factsOf(g));
    }
    List<String> top(Map<String, int> m, Iterable<String> keys) => keys.toList()..sort((a, b) => m[b] == m[a] ? a.compareTo(b) : m[b]!.compareTo(m[a]!));
    final yours = top(own, own.keys.where((k) => own[k]! >= 2)).take(20).toList();
    return (yours: yours, others: top(all, all.keys.where((k) => !yours.contains(k))));
  }

  /// Find covers and types for my games, a few seconds apart so the free services do not mind.
  Future<void> learn([http.Client? client, Duration pause = const Duration(milliseconds: 1200)]) async {
    if (learning) return;
    learning = true;
    var failures = 0;
    try {
      while (true) {
        final now = DateTime.now();
        final next = mine.where((g) {
          final k = norm(g.name), seen = library[k];
          final facts = (seen?.facts ?? _listed[k]?.facts) != null, cover = (seen?.goodCover ?? false) || _listed[k]?.img != null;
          return !(facts && cover) && (seen?.name == null || now.difference(seen!.at).inDays > 14);
        }).firstOrNull;
        if (next == null) break;
        final k = norm(next.name), listed = _listed[k], seen = library[k];
        try {
          final facts = listed?.facts ?? seen?.facts;
          final found = facts == null ? await lookUp(next.name, client: client, exact: true) : null;
          final cover = listed?.img != null || (seen?.goodCover ?? false) ? null : coverFor(next.name, await searchStore(next.name, prefs.main, client: client));
          library[k] = Known(now, name: next.name, img: cover ?? (seen?.goodCover ?? false ? seen!.img : null) ?? listed?.img ?? found?.img ?? seen?.img, facts: facts ?? found?.facts, prices: seen?.prices ?? const {});
          failures = 0;
        } catch (_) {
          if (++failures >= 3) break; // offline or refused: carry on next time the app opens
        }
        await Future<void>.delayed(pause);
        await _saveLibrary();
        notifyListeners();
      }
    } finally {
      learning = false;
    }
  }

  /// Saved apart from the tags, so the daily check can never overwrite them.
  Future<void> markNotified(String key) => _disk.setStringList('notified', [...(notified..add(key))]);

  /// Keep an eye on a game, or stop. [g] carries what is known about it, for games the daily list does not have.
  void watch(Game g) {
    if (!wants.remove(g.k)) {
      wants.add(g.k);
      dismissed.remove(g.k);
      _remember(g);
    }
    save();
  }

  void dismiss(Game g) {
    dismissed.add(g.k);
    wants.remove(g.k);
    _remember(g);
    save();
  }

  void _remember(Game g) {
    final seen = library[g.k];
    library[g.k] = Known(DateTime.now(), name: g.name, img: seen?.goodCover ?? false ? seen!.img : g.img ?? seen?.img, facts: g.facts ?? seen?.facts, prices: _listed.containsKey(g.k) ? const {} : g.prices);
    _saveLibrary();
  }
}

/// Everything there is to know about one game by name, whether or not it is on the daily list. Null when nothing matches.
Future<Game?> findGame(String name, Store store, {http.Client? client}) async {
  final listed = store.byKey[norm(name)];
  final priced = listed?.prices[store.prefs.main] != null;
  if (priced && listed!.facts != null) return listed;
  final found = priced ? [listed!] : await searchStore(name, store.prefs.main, client: client);
  final k = norm(name);
  final hit = found.where((g) => g.k == k).firstOrNull ?? found.firstOrNull;
  Game? about;
  try {
    about = await lookUp(hit?.name ?? name, client: client, exact: hit != null);
  } catch (_) {/* the price alone is still worth showing */}
  if (hit == null) return about;
  final known = store.byKey[hit.k];
  return Game(k: hit.k, name: known?.name ?? hit.name, img: known?.img ?? hit.img ?? about?.img, about: known?.about, free: hit.free, facts: known?.facts ?? about?.facts, prices: {...hit.prices, ...?known?.prices});
}

/// Look up a game by name. Null when nothing matches; throws when offline. [exact] refuses near misses.
Future<Game?> lookUp(String name, {http.Client? client, bool exact = false}) async {
  final get = client?.get ?? http.get;
  Future<Map<String, dynamic>> json(Uri u) async {
    final r = await get(u).timeout(const Duration(seconds: 20));
    if (r.statusCode != 200) throw http.ClientException('Status ${r.statusCode}');
    return jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
  }

  final k = norm(name);
  List<Map<String, dynamic>> items = const [];
  for (final term in {name.replaceAll(RegExp('[:™®]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim(), k}) {
    final found = await json(Uri.https('store.steampowered.com', '/api/storesearch/', {'term': term, 'cc': 'us', 'l': 'en'}));
    items = List<Map<String, dynamic>>.from(found['items'] as List);
    if (items.any((i) => norm(i['name'] as String) == k)) break;
  }
  bool near(Map<String, dynamic> i) {
    final other = norm(i['name'] as String);
    return other.startsWith('$k ') || k.startsWith('$other ');
  }

  final hit = items.where((i) => norm(i['name'] as String) == k).firstOrNull ?? items.where(near).firstOrNull ?? (exact ? null : items.firstOrNull);
  if (hit == null) return null;
  final d = await json(Uri.https('steamspy.com', '/api.php', {'request': 'appdetails', 'appid': '${hit['id']}'}));
  final pos = d['positive'] as int? ?? 0, n = pos + (d['negative'] as int? ?? 0);
  final tags = d['tags'];
  final title = hit['name'] as String;
  return Game(
      k: norm(title),
      name: title,
      img: hit['tiny_image'] as String?,
      facts: n == 0 ? null : Facts(pos: (100 * pos / n).round(), n: n, hours: ((d['median_forever'] as int? ?? 0) / 60).round(), tags: tags is Map ? List<String>.from(tags.keys) : const [], steam: hit['id'] as int));
}
