import 'dart:math';

final _noise = RegExp(
    r'\b(ps4|ps5|playstation( ?[45])?|version|for|edition|editions|standard|definitive|deluxe|digital|complete|royal|ultimate|gold|premium|goty|game of the year|directors cut|director s cut|remastered|remaster|enhanced|legendary|collection|bundle|redux|classic|20 year celebration|special|the|marvel s|marvels|marvel|tom clancy s|tom clancys)\b');
const _accents = {'à': 'a', 'á': 'a', 'â': 'a', 'ä': 'a', 'ã': 'a', 'å': 'a', 'ç': 'c', 'è': 'e', 'é': 'e', 'ê': 'e', 'ë': 'e', 'ì': 'i', 'í': 'i', 'î': 'i', 'ï': 'i', 'ñ': 'n', 'ò': 'o', 'ó': 'o', 'ô': 'o', 'ö': 'o', 'õ': 'o', 'ō': 'o', 'ù': 'u', 'ú': 'u', 'û': 'u', 'ü': 'u', 'ū': 'u'};

/// Same game, any edition, gives the same key. Kept in step with norm() in prices/lib.mjs.
String norm(String s) {
  final base = s
      .replaceAll(RegExp('[™®©℠]'), ' ')
      .toLowerCase()
      .split('')
      .map((c) => _accents[c] ?? c)
      .join()
      .replaceAll(RegExp('[^a-z0-9]+'), ' ')
      .replaceAllMapped(RegExp(r'\b(ii|iii|iv)\b'), (m) => const {'ii': '2', 'iii': '3', 'iv': '4'}[m[1]]!);
  final short = base.replaceAll(_noise, ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  return short.isEmpty ? base.trim() : short;
}

/// A PlayStation store the app can follow. Kept in step with REGIONS in prices/lib.mjs.
class Shop {
  const Shop(this.name, this.before, this.after, this.cents);
  final String name, before, after;
  final bool cents;

  String money(double v) {
    final (whole, part) = cents ? (v.toStringAsFixed(2).split('.').first, '.${v.toStringAsFixed(2).split('.').last}') : ('${v.round()}', '');
    return '$before${whole.replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]},')}$part$after';
  }
}

const shops = {
  'us': Shop('United States', '\$', '', true),
  'gb': Shop('United Kingdom', '£', '', true),
  'ie': Shop('Ireland (euro)', '€', '', true),
  'ca': Shop('Canada', 'C\$', '', true),
  'au': Shop('Australia', 'A\$', '', true),
  'in': Shop('India', 'Rs ', '', false),
  'za': Shop('South Africa', 'R ', '', false),
  'tr': Shop('Turkey', '', ' TL', false),
  'ae': Shop('UAE', '', ' AED', false),
};

class Price {
  const Price({required this.now, required this.was, required this.low, required this.url, this.ends, this.ps4 = false, this.h = const []});
  final double now, was, low;
  final String url;
  final DateTime? ends;

  /// The PS4 version. Plays on PS5, but without the PS5 upgrades.
  final bool ps4;

  /// The days the price changed, oldest first, as [day, price].
  final List<dynamic> h;
  List<(DateTime, double)> get history => [for (final e in h) (DateTime.parse(e[0] as String), (e[1] as num).toDouble())];

  /// The cheapest it has been since the list began to keep track.
  (DateTime, double)? get lowest => history.fold(null, (a, b) => a == null || b.$2 < a.$2 ? b : a);

  /// On sale, but it was clearly cheaper before.
  bool get beenCheaper => lowest != null && now > lowest!.$2 * 1.25;
  bool get onSale => now < was;
  Map<String, dynamic> toJson() => {'now': now, 'was': was, 'low': low, 'url': url, 'ends': ends?.toIso8601String(), 'ps4': ps4, 'h': h};
  factory Price.fromJson(Map<String, dynamic> j) => Price(
      now: (j['now'] as num).toDouble(),
      was: (j['was'] as num).toDouble(),
      low: ((j['low'] ?? j['now']) as num).toDouble(),
      url: j['url'] as String,
      ends: DateTime.tryParse(j['ends'] as String? ?? ''),
      ps4: j['ps4'] == true,
      h: j['h'] as List? ?? const []);
}

class Facts {
  const Facts({this.pos = 0, this.n = 0, this.hours = 0, this.tags = const [], this.steam, this.stars, this.starred = 0, this.critics, this.like = const []});

  /// Share of Steam players who liked it (0 to 100), how many voted, typical hours played.
  final int pos, n, hours;

  /// Most voted first.
  final List<String> tags;
  final int? steam;

  /// PlayStation players' average out of 5, how many rated it, and the critics' average out of 100.
  final double? stars;
  final int starred;
  final int? critics;

  /// Games its players also like.
  final List<String> like;
  /// What kind of game it is: its main tags, plus whether it can only be played online.
  Set<String> get kinds => {...tags.take(8), if (onlineOnly) 'Online only'};
  bool get onlineOnly => tags.isNotEmpty && !tags.take(12).contains('Singleplayer') && tags.take(8).any((t) => t.contains('Multiplayer') || t.contains('Online') || t.contains('PvP') || t.contains('MMO'));
  bool top(int count, Set<String> any) => tags.take(count).any(any.contains);
  Map<String, dynamic> toJson() => {'pos': pos, 'n': n, 'h': hours, 'tags': tags, 'id': steam, 'ps': stars, 'psn': starred, 'crit': critics, 'like': like};
  static Facts? fromJson(Map<String, dynamic>? j) => j == null
      ? null
      : Facts(
          pos: j['pos'] as int? ?? 0,
          n: j['n'] as int? ?? 0,
          hours: j['h'] as int? ?? 0,
          tags: List<String>.from(j['tags'] as List? ?? const []),
          steam: j['id'] as int?,
          stars: (j['ps'] as num?)?.toDouble(),
          starred: j['psn'] as int? ?? 0,
          critics: j['crit'] as int?,
          like: List<String>.from(j['like'] as List? ?? const []));
}

/// What a player asked for about one kind of game. Kinds are never listed here: they are whatever tags the games have. Without one, Tonight decides from their games.
enum Wish {
  more('Show me more'), last('Show last'), never('Never show');

  const Wish(this.label);
  final String label;
}

class Game {
  const Game({required this.k, required this.name, this.img, this.about, this.prices = const {}, this.facts, this.free = false});
  final String k, name;

  /// Free to play, so it has no price anywhere.
  final bool free;
  final String? img, about;

  /// By store: 'us', 'in'...
  final Map<String, Price> prices;
  final Facts? facts;
  bool get onSale => prices.values.any((p) => p.onSale);
  factory Game.fromJson(Map<String, dynamic> j, [Map<String, Price> prices = const {}]) => Game(
      k: j['k'] as String,
      name: (j['name'] as String).replaceAll(RegExp(r'\s*[|(]?\s*(for )?PS[45]( ?(&|and) ?PS[45])?\)?\s*$'), ''),
      img: j['img'] as String?,
      about: j['about'] as String?,
      free: j['free'] == true,
      prices: prices,
      facts: Facts.fromJson(j['f'] as Map<String, dynamic>?));
}

class Prefs {
  const Prefs({this.stores = const ['us'], this.limit, this.wantLimit, this.extra, this.wishes = const {}});

  /// Stores this player can buy from. The first is the main one, and its currency is used everywhere.
  final List<String> stores;
  String get main => stores.first;
  Shop get shop => shops[main]!;

  /// The most to pay for a game, and for one they are keeping an eye on, in the main store's currency. Null is no limit.
  final double? limit, wantLimit;

  /// What gift cards and fees add in the other stores, in percent. Null until the user says.
  final double? extra;

  /// What they asked for, by kind of game. Empty until they ask.
  final Map<String, Wish> wishes;
  bool _asked(Facts f, Wish w) => wishes.isNotEmpty && f.kinds.any((k) => wishes[k] == w);
  String? never(Facts f) => f.kinds.where((k) => wishes[k] == Wish.never).firstOrNull;

  /// A kind they want more of is not pushed down for also being one they want last.
  bool last(Facts f) => _asked(f, Wish.last) && !_asked(f, Wish.more);
  Prefs withWish(String kind, Wish? w) => copy(wishes: {for (final e in wishes.entries) if (e.key != kind) e.key: e.value, kind: ?w});
  Prefs copy({List<String>? stores, double? Function()? limit, double? Function()? wantLimit, double? Function()? extra, Map<String, Wish>? wishes}) => Prefs(
      stores: stores ?? this.stores,
      limit: limit == null ? this.limit : limit(),
      wantLimit: wantLimit == null ? this.wantLimit : wantLimit(),
      extra: extra == null ? this.extra : extra(),
      wishes: wishes ?? this.wishes);
  Map<String, dynamic> toJson() => {'stores': stores, 'limit': limit, 'wantLimit': wantLimit, 'extra': extra, 'wishes': wishes.map((k, w) => MapEntry(k, w.name))};
  factory Prefs.fromJson(Map<String, dynamic> j) {
    final stores = [for (final s in j['stores'] as List? ?? const []) if (shops.containsKey(s)) s as String];
    // Choices saved by the earlier versions, which had a fixed list of kinds.
    const before = {
      'coop': ['Local Co-Op', 'Split Screen', 'Co-op'], 'co-op': ['Local Co-Op', 'Split Screen', 'Co-op'], 'online': ['Online only'], 'horror': ['Horror', 'Survival Horror', 'Psychological Horror'],
      'anime': ['Anime', 'Visual Novel'], 'sports': ['Sports'], 'turns': ['Turn-Based', 'Turn-Based Combat', 'Turn-Based Strategy', 'Turn-Based Tactics'], 'flat': ['2D', 'Pixel Graphics'],
    };
    return Prefs(
        // Before stores could be chosen, everyone had these two.
        stores: stores.isNotEmpty ? stores : j.containsKey('indiaExtra') ? const ['us', 'in'] : const ['us'],
        limit: (j['limit'] as num?)?.toDouble(),
        wantLimit: (j['wantLimit'] as num?)?.toDouble(),
        extra: ((j['extra'] ?? j['indiaExtra']) as num?)?.toDouble(),
        wishes: {
          for (final (key, w) in [('later', Wish.last), ('avoid', Wish.never)])
            for (final old in j[key] as List? ?? const [])
              for (final k in before[old] ?? const <String>[]) k: w,
          for (final e in (j['wishes'] as Map? ?? const {}).entries) '${e.key}': ?Wish.values.asNameMap()[e.value],
        });
  }
}

/// Tags that say nothing about taste.
const _noiseTags = {'Sexual Content', 'Nudity', 'Great Soundtrack', 'Classic', 'Remake', 'Remaster', 'Moddable', 'Controller', 'Early Access', 'Indie', 'Violent', 'Gore', 'Mature', 'LGBTQ+', '3D'};

/// One game the player has shown an opinion on. [how] is 'finished', 'play', 'have' or 'want'.
typedef Signal = ({String k, String name, String how, double weight, Facts facts});

class _Point {
  _Point(this.s, this.v);
  final Signal s;
  final Map<String, double> v;
}

/// What someone likes, worked out only from their own games. Four things count:
/// the kinds of game they keep coming back to, how close a game is to single ones they liked,
/// whether players of those games also like it, and how close it is to games they dropped.
class Taste {
  /// Chosen by measuring: tool/measure.dart hides games people like and sees how high they rank.
  static const _overall = 1.0, _players = 0.15, _dislike = 0.3;
  Taste._(this._rarity, this._profile, this._liked, this._disliked, this._more, this._hours);
  final Map<String, double> _rarity, _profile;
  final List<_Point> _liked, _disliked;
  final Set<String> _more;
  final int _hours;
  List<double> _ladder = const [];
  final Map<Facts, double> _raw = Map.identity();

  /// [known] is every game there are facts for, by key.
  factory Taste.learn(List<Signal> signals, Map<String, Facts> known, {Set<String> more = const {}}) {
    final all = known.values.toList();
    final count = <String, int>{};
    for (final f in all) {
      for (final t in f.tags) {
        count[t] = (count[t] ?? 0) + 1;
      }
    }
    final rarity = {for (final e in count.entries) if (!_noiseTags.contains(e.key)) e.key: log((all.length + 1) / (e.value + 1)) + 0.15};
    final points = [for (final s in signals) _Point(s, _vector(s.facts, rarity))];
    final profile = <String, double>{};
    for (final p in points) {
      p.v.forEach((t, x) => profile[t] = (profile[t] ?? 0) + p.s.weight * x);
    }
    final size = sqrt(profile.values.fold(0.0, (a, x) => a + x * x));
    if (size > 0) profile.updateAll((_, x) => x / size);

    final finished = [for (final s in signals) if (s.how == 'finished' && s.facts.hours > 0) s.facts.hours]..sort();
    final taste = Taste._(rarity, profile, [for (final p in points) if (p.s.weight >= 0.75) p], [for (final p in points) if (p.s.weight <= -0.5) p], more,
        finished.length < 3 ? 0 : finished[finished.length ~/ 2]);
    taste._ladder = [for (final e in known.entries) taste._score(e.value, e.key)]..sort();
    return taste;
  }

  bool get known => _liked.length >= 3;

  static Map<String, double> _vector(Facts f, Map<String, double> rarity) {
    final v = {for (final (i, t) in f.tags.indexed) if (rarity[t] != null) t: (1 - i / 25) * rarity[t]!};
    final size = sqrt(v.values.fold(0.0, (a, x) => a + x * x));
    return size == 0 ? v : v.map((t, x) => MapEntry(t, x / size));
  }

  static double _dot(Map<String, double> a, Map<String, double> b) => a.entries.fold(0.0, (s, e) => s + e.value * (b[e.key] ?? 0));

  /// How alike two games are, from 0 to 1: same kind of game, plus whether the same people play both.
  static double _near(Map<String, double> v, Facts f, String k, _Point p) =>
      (1 - _players) * _dot(v, p.v) + (f.like.contains(p.s.k) || p.s.facts.like.contains(k) ? _players : 0);

  double _score(Facts f, String k) => _raw[f] ??= () {
        final v = _vector(f, _rarity);
        final near = [for (final p in _liked) _near(v, f, k, p) * sqrt(p.s.weight)]..sort((a, b) => b.compareTo(a));
        final closest = near.take(3).indexed.fold(0.0, (a, e) => a + e.$2 * const [0.5, 0.3, 0.2][e.$1]);
        final bad = _disliked.fold(0.0, (a, p) => max(a, _near(v, f, k, p)));
        return _overall * _dot(v, _profile) + closest - _dislike * bad * bad;
      }();

  /// Share of all known games that are no more like them than this one.
  double _rank(Facts f, String k) {
    final x = _score(f, k);
    var (lo, hi) = (0, _ladder.length);
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      _ladder[mid] <= x ? lo = mid + 1 : hi = mid;
    }
    return lo / _ladder.length;
  }

  double _asked(Facts f) => _more.isNotEmpty && f.kinds.any(_more.contains) ? 1.4 : 1;

  /// How strong the match is: near 0 for an average game, 1 for the very closest ones.
  double match(Facts f, String k) {
    if (_liked.isEmpty || _ladder.isEmpty) return 0.7 * _asked(f);
    final (middle, top) = (_ladder[_ladder.length ~/ 2], _ladder[(_ladder.length * 0.995).floor()]);
    return top <= middle ? 0.7 : ((_score(f, k) - middle) / (top - middle)).clamp(0.02, 1.2) * _asked(f);
  }

  /// Better than two thirds of all known games. That works for any taste, broad or narrow.
  bool fits(Facts f, String k) => !known || _ladder.isEmpty || _rank(f, k) * _asked(f) >= 0.66;
  double alike(Facts a, Facts b) => _dot(_vector(a, _rarity), _vector(b, _rarity));

  /// 'Because you finished Mafia and play Warframe.' Null when nothing they like is close.
  String? because(Facts f, String k) {
    final v = _vector(f, _rarity);
    final near = [for (final p in _liked) if (p.s.k != k) (_near(v, f, k, p), p.s.name, p.s.how)]..sort((a, b) => b.$1.compareTo(a.$1));
    final top = near.where((e) => e.$1 >= 0.22 && e.$1 >= near.first.$1 * 0.7).take(2).toList();
    if (top.isEmpty) return null;
    if (top.length == 1) return 'Because you ${top[0].$3} ${top[0].$2}.';
    return top[0].$3 == top[1].$3 ? 'Because you ${top[0].$3} ${top[0].$2} and ${top[1].$2}.' : 'Because you ${top[0].$3} ${top[0].$2} and ${top[1].$3} ${top[1].$2}.';
  }

  /// What this player in particular would like about it, and how long it is next to what they finish.
  String? appeal(Facts f) {
    final v = _vector(f, _rarity);
    final shared = [for (final e in v.entries) if ((_profile[e.key] ?? 0) > 0) (e.value * _profile[e.key]!, e.key)]..sort((a, b) => b.$1.compareTo(a.$1));
    final traits = shared.take(3).map((e) => _plain(e.$2)).toList();
    if (!known || traits.isEmpty) return null;
    final list = traits.length == 1 ? traits[0] : '${traits.sublist(0, traits.length - 1).join(', ')} and ${traits.last}';
    final story = f.top(12, {'Singleplayer', 'Story Rich'}) && !f.onlineOnly;
    final length = f.hours == 0 || !story || _hours == 0
        ? ''
        : f.hours <= _hours * 0.6
            ? ' About ${f.hours} hours, shorter than most games you finish.'
            : f.hours >= _hours * 1.7
                ? ' About ${f.hours} hours, a long one by your standards.'
                : ' About ${f.hours} hours, the length you usually finish.';
    return 'Has a lot of what you like: $list.$length';
  }

  static String _plain(String tag) => const {
        'Story Rich': 'strong story', 'Singleplayer': 'solo play', 'Open World': 'open world', 'Third Person': 'third-person view', 'First-Person': 'first-person view', 'Choices Matter': 'choices that matter',
        'Multiplayer': 'playing with others', 'Difficult': 'challenge', 'Souls-like': 'Souls-style fights', 'Hack and Slash': 'hack and slash', 'Character Customization': 'building your own character', 'Beautiful': 'good looks',
      }[tag] ??
      (tag == tag.toUpperCase() || tag.contains('RPG') || tag.contains('FPS') ? tag : tag.toLowerCase());
}

enum Call { buy, wait, skip }

class Verdict {
  const Verdict(this.call, this.reason, {this.because, this.appeal, this.cost, this.store, this.later = false, this.score = 0, this.unknown = false});

  /// Nobody's ratings are known, so there is nothing to judge by.
  final bool unknown;
  final Call call;
  final String reason;

  /// Written for this player: which of their games it is like, and what they would like about it.
  final String? because, appeal;

  /// Cheapest real cost in the main currency, and the store it is from.
  final double? cost;
  final String? store;
  final bool later;

  /// How much this player would probably like it. Only for sorting.
  final double score;
}

/// How good a game is by everyone who reviews it, from 0 to 1, and how many separate groups said so.
/// Steam players, PlayStation players and critics each get a say. Few votes, or only one group, count for less.
({double score, int sources}) quality(Facts f) {
  var (sum, weight, sources) = (0.5 * 0.25, 0.25, 0);
  void add(double score, double trust) {
    sum += score.clamp(0, 1) * trust;
    weight += trust;
    sources++;
  }

  if (f.n >= 200) add(((f.pos * f.n + 80 * 500) / (f.n + 500) - 65) / 32, 0.4);
  if (f.stars case final s? when f.starred >= 100) add(((s * f.starred + 4.2 * 200) / (f.starred + 200) - 3.5) / 1.35, 0.35);
  if (f.critics case final c?) add((c - 55) / 38, 0.25);
  return (score: sum / weight, sources: sources);
}

/// What the lists are sorted by: mostly how well it matches them, then how good and how widely played it is.
double standing(double match, Facts f) => match * sqrt(quality(f).score * min(1, log(f.n + 3 * f.starred + 2) / log(500000)));

/// Good according to at least two of the three groups, or to a very large number of players.
bool loved(Facts f) {
  final q = quality(f);
  return q.score >= (q.sources >= 2 ? 0.62 : 0.68) && f.n + f.starred >= (q.sources >= 2 ? 3000 : 15000);
}

/// 'Loved by PlayStation players, Steam players and critics.' Only ever names the ones who loved it.
String? praise(Facts f) {
  final by = [if ((f.stars ?? 0) >= 4.4 && f.starred >= 500) 'PlayStation players', if (f.pos >= 85 && f.n >= 1000) 'Steam players', if ((f.critics ?? 0) >= 80) 'critics'];
  return by.isEmpty ? null : 'Loved by ${by.length == 1 ? by[0] : '${by.sublist(0, by.length - 1).join(', ')} and ${by.last}'}.';
}

/// Buy, Wait or Skip for this one player. [rates] is how much of each store's money makes a dollar.
Verdict judge(Game g, {required Taste taste, required Set<String> owned, required Set<String> wants, required Prefs prefs, required Map<String, double> rates}) {
  final f = g.facts;
  if (owned.contains(g.k)) return const Verdict(Call.skip, 'You already have this one.');

  double? cost;
  String? store;
  for (final s in prefs.stores) {
    final p = g.prices[s];
    final (rate, home) = (rates[s], rates[prefs.main]);
    if (p == null || (s != prefs.main && (rate == null || home == null))) continue;
    // Another store only counts once its card fees are known, or when the main one does not sell the game.
    if (s != prefs.main && prefs.extra == null && cost != null) continue;
    final c = s == prefs.main ? p.now : p.now / rate! * home! * (1 + (prefs.extra ?? 0) / 100);
    if (cost == null || c < cost) (cost, store) = (c, s);
  }
  final want = wants.contains(g.k);
  final later = f != null && prefs.last(f);
  Verdict skip(String why) => Verdict(Call.skip, why, cost: cost, store: store, later: later);
  if (!want) {
    if (f == null) return Verdict(Call.skip, 'Not enough known about this one to say it is worth it.', cost: cost, store: store, unknown: true);
    if (prefs.never(f) case final k?) return skip('$k, which you asked never to see.');
    if (!taste.fits(f, g.k)) return skip('Not much like the games you enjoy.');
    if (!loved(f)) return skip('Your kind of game, but not a standout. There are better ones for your money.');
  }
  // Nearly every game goes on sale sooner or later, so full price is never a Buy.
  final ok = cost != null && g.prices[store]!.onSale && !g.prices[store]!.beenCheaper && cost <= ((want ? prefs.wantLimit ?? prefs.limit : prefs.limit) ?? double.infinity);
  final match = f == null ? 0.0 : taste.match(f, g.k);
  return Verdict(ok ? Call.buy : Call.wait, g.about ?? (f == null ? null : praise(f)) ?? 'You are keeping an eye on this one.',
      because: f == null ? null : taste.because(f, g.k), appeal: f == null ? null : taste.appeal(f), cost: cost, store: store, later: later, score: f == null ? 0 : standing(match, f));
}

/// Best first. The day nudges the order a little, so the list feels fresh without losing its best picks.
int Function((Game, Verdict), (Game, Verdict)) byAppeal(int day) {
  double score((Game, Verdict) e) => e.$2.score * (0.92 + 0.16 * Random(e.$1.k.hashCode ^ day).nextDouble());
  return (a, b) => a.$2.later != b.$2.later ? (a.$2.later ? 1 : -1) : score(b).compareTo(score(a));
}

/// The top of a sorted list, without ten games that are all the same: each pick makes games like it wait their turn.
List<(Game, Verdict)> varied(List<(Game, Verdict)> sorted, Taste taste, int count) {
  final pool = sorted.take(count * 5).toList();
  final close = List.filled(pool.length, 0.0), out = <(Game, Verdict)>[];
  while (out.length < count && out.length < pool.length) {
    var best = -1, top = double.negativeInfinity;
    for (final (i, e) in pool.indexed) {
      if (close[i].isInfinite) continue;
      final x = e.$2.score - 0.35 * close[i] - (e.$2.later ? 1 : 0);
      if (x > top) (best, top) = (i, x);
    }
    final pick = pool[best];
    out.add(pick);
    close[best] = double.infinity;
    for (final (i, e) in pool.indexed) {
      if (close[i].isInfinite || e.$1.facts == null || pick.$1.facts == null) continue;
      close[i] = max(close[i], seriesOf(e.$1.k) == seriesOf(pick.$1.k) ? 1 : taste.alike(e.$1.facts!, pick.$1.facts!));
    }
  }
  return out;
}

/// 'far cry 4' and 'far cry primal' are one series.
String seriesOf(String k) => k.split(' ').where((w) => w != 'a' && w != 'of').take(2).join(' ');

/// Games whose name fits what was typed, best fit first: the start of the name, any part of it, its initials ('gta'), or else a small typo.
List<Game> matching(String typed, Iterable<Game> games) {
  final q = norm(typed), short = q.replaceAll(' ', '');
  if (q.isEmpty) return const [];
  int? fit(Game g) => g.k == q
      ? 0
      : g.k.startsWith(q)
          ? 1
          : short.length >= 2 && g.k.split(' ').map((w) => int.tryParse(w) == null ? w[0] : w).join().startsWith(short)
              ? 2
              : g.k.contains(q)
                  ? 3
                  : null;
  List<Game> sorted(int? Function(Game) by) {
    final hits = [for (final (i, g) in games.indexed) if (by(g) case final x?) (x, i, g)]..sort((a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2.compareTo(b.$2));
    return [for (final h in hits) h.$3];
  }

  final hits = sorted(fit);
  if (hits.isNotEmpty || q.length < 4) return hits;
  final slips = q.length < 8 ? 1 : 2;
  return sorted((g) {
    // As long as what was typed, so half a name can be misspelled too.
    final d = [_slips(q, g.k, slips), if (g.k.length > q.length) _slips(q, g.k.substring(0, q.length), slips)].reduce(min);
    return d <= slips ? d : null;
  });
}

/// How many letters to add, drop or change to turn [a] into [b]. Gives up above [limit].
int _slips(String a, String b, int limit) {
  if ((a.length - b.length).abs() > limit) return limit + 1;
  var row = List.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final next = [i];
    for (var j = 1; j <= b.length; j++) {
      next.add(min(min(next[j - 1], row[j]) + 1, row[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1)));
    }
    if (next.reduce(min) > limit) return limit + 1;
    row = next;
  }
  return row.last;
}

/// The games named in text copied from anywhere, one to a line or with commas, and how many lines were not games.
({Map<String, String> found, int missed}) gamesIn(String text, Map<String, Game> known) {
  final found = <String, String>{};
  var missed = 0;
  bool add(String s) {
    final g = known[norm(s.replaceFirst(RegExp(r'^\s*(\d+[.)]|[-*•])\s+'), ''))];
    if (g != null) found[g.k] = g.name;
    return g != null;
  }

  for (final line in text.split(RegExp(r'[\n\r\t;]+'))) {
    if (!line.contains(RegExp('[A-Za-z]')) || add(line)) continue;
    for (final part in line.split(',')) {
      if (!add(part)) missed++;
    }
  }
  return (found: found, missed: missed);
}

String notifyKey(Game g, Verdict v) => '${g.k}@${v.cost?.toStringAsFixed(2)}';

/// What is worth a notification: every sale on a game they are keeping an eye on, then the one best Buy.
List<(Game, Verdict)> pickNotifications(List<(Game, Verdict)> judged, Set<String> wants, Set<String> alreadySent) {
  final fresh = judged.where((e) => e.$1.onSale && e.$2.cost != null && !alreadySent.contains(notifyKey(e.$1, e.$2))).toList();
  final best = fresh.where((e) => !wants.contains(e.$1.k) && e.$2.call == Call.buy && !e.$2.later).toList()..sort((a, b) => b.$2.score.compareTo(a.$2.score));
  return [...fresh.where((e) => wants.contains(e.$1.k)), ...best.take(1)];
}

abstract final class Tag {
  static const playing = 'Playing', backlog = 'Backlog', finished = 'Finished', dropped = 'Dropped';
  static const all = [playing, backlog, finished, dropped];

  /// Names used by the first version.
  static const _old = {'Want to play': backlog, 'Hidden': dropped, 'No tag': dropped};
}

enum Feel {
  loved('Loved it', 2), okay('Just okay', 0.1), no('Not for me', -1);

  const Feel(this.label, this.weight);
  final String label;
  final double weight;
}

class MyGame {
  MyGame(this.name, this.tag, {this.effort, this.note = '', this.installed = false, this.last = false, this.feel});
  final String name;
  String tag, note;

  /// 0 easy, 1 some effort, 2 needs real energy. Null means work it out from the kind of game.
  int? effort;
  bool installed;

  /// Only suggest when little else fits.
  bool last;
  Feel? feel;

  /// How much this game says about taste.
  double get weight => feel?.weight ?? switch (tag) { Tag.playing => 1.5, Tag.finished => 1, Tag.backlog => 0.4, Tag.dropped => -0.3, _ => 0.4 };
  String get how => tag == Tag.playing ? 'play' : tag == Tag.finished ? 'finished' : 'have';

  Map<String, dynamic> toJson() => {'name': name, 'tag': tag, 'effort': effort, 'note': note, 'installed': installed, 'last': last, 'feel': feel?.name};
  factory MyGame.fromJson(Map<String, dynamic> j) {
    final tag = j['tag'] as String;
    return MyGame(j['name'] as String, Tag._old[tag] ?? tag,
        effort: (j['effort'] as int?)?.clamp(0, 2),
        note: j['note'] as String? ?? '',
        installed: j['installed'] == true,
        last: j['last'] == true,
        // The old 'No tag' meant undecided, so it should not count against that kind of game.
        feel: Feel.values.asNameMap()[j['feel']] ?? (tag == 'No tag' ? Feel.okay : null));
  }
}

enum Energy {
  low('Low'), okay('Okay'), up('Up for it');

  const Energy(this.label);
  final String label;
}

int effortOf(MyGame g, Facts? f) =>
    g.effort ??
    (f == null
        ? 1
        : f.top(8, {'Souls-like', 'Difficult', 'Hardcore'})
            ? 2
            : f.top(8, {'Casual', 'Relaxing', 'Arcade', 'Racing', 'Battle Royale', 'Family Friendly', 'Farming Sim'})
                ? 0
                : 1);

const sessions = ['Good for a quick go. Stop whenever you like.', 'Give it an hour or so.', 'This one needs a proper session, so give it the evening.'];

/// What to play now from what is installed, and what to install from the backlog. Same seed, same answer.
({MyGame? play, MyGame? install}) pickTonight(Energy e, List<MyGame> games, Facts? Function(MyGame) facts, Taste taste, int seed) {
  final rnd = Random(seed);
  MyGame? draw(Iterable<MyGame> from) {
    double weight(MyGame g) {
      final f = facts(g), gap = e.index - effortOf(g, f);
      if (gap < 0) return 0;
      final liking = f == null ? 1.0 : 0.6 + taste.match(f, norm(g.name));
      return const [6.0, 1.0, 0.15][gap] * (g.tag == Tag.playing ? 2 : 1) * liking * (g.last ? 0.05 : 1);
    }

    final pool = [for (final g in from) (g, weight(g))].where((x) => x.$2 > 0).toList();
    if (pool.isEmpty) return null;
    var x = rnd.nextDouble() * pool.fold(0.0, (a, p) => a + p.$2);
    for (final (g, w) in pool) {
      x -= w;
      if (x <= 0) return g;
    }
    return pool.last.$1;
  }

  final live = games.where((g) => g.tag == Tag.playing || g.tag == Tag.backlog);
  return (play: draw(live.where((g) => g.installed)), install: draw(live.where((g) => !g.installed)));
}
