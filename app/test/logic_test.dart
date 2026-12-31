import 'package:flutter_test/flutter_test.dart';
import 'package:tonight/logic.dart';

const western = ['Open World', 'Story Rich', 'Western', 'Horses', 'Action', 'Singleplayer'];
const crime = ['Open World', 'Crime', 'Story Rich', 'Action', 'Singleplayer', 'Third Person'];
const farm = ['Farming Sim', 'Relaxing', 'Pixel Graphics', 'Casual', 'Singleplayer', '2D'];
const souls = ['Souls-like', 'Dark Fantasy', 'Difficult', 'RPG', 'Singleplayer', 'Open World'];

Facts facts(List<String> tags, {int pos = 93, int n = 50000}) => Facts(pos: pos, n: n, hours: 20, tags: tags);
Price at(double now, double was) => Price(now: now, was: was, low: now, url: '');
Game game(String name, List<String> tags, {double? us = 10, double? rs, int pos = 93, int n = 50000}) =>
    Game(k: norm(name), name: name, facts: facts(tags, pos: pos, n: n), prices: {'us': ?(us == null ? null : at(us, 60)), 'in': ?(rs == null ? null : at(rs, 5000))});

Signal said(String name, List<String> tags, {double weight = 1, List<String> like = const []}) =>
    (k: norm(name), name: name, how: 'finished', weight: weight, facts: Facts(pos: 93, n: 50000, hours: 20, tags: tags, like: like));
final everything = {'w': facts(western), 'c1': facts(crime), 'c2': facts(crime), for (var i = 0; i < 12; i++) 'f$i': facts(farm), for (var i = 0; i < 4; i++) 's$i': facts(souls)};
final fan = [said('Red Dead Redemption 2', western), said('Sleeping Dogs', crime), said('Grand Theft Auto V', crime)];
final taste = Taste.learn(fan, everything);
const rates = {'us': 1.0, 'in': 90.0};

void main() {
  Verdict v(Game g, {Set<String> owned = const {}, Set<String> wants = const {}, Prefs p = const Prefs(limit: 20, wantLimit: 30)}) => judge(g, taste: taste, owned: owned, wants: wants, prefs: p, rates: rates);

  test('names match the price job', () {
    expect(norm('Mafia: Definitive Edition for PS5®'), norm('Mafia: Definitive Edition'));
    expect(norm('God of War Ragnarök'), norm('God of War Ragnarok'));
    expect(norm('Kingdom Come: Deliverance II Royal Edition'), norm('Kingdom Come: Deliverance 2'));
    expect(norm('Batman™: Arkham Knight'), 'batman arkham knight');
    expect(norm('Marvel’s Spider-Man: Game of the Year Edition'), 'spider man');
    expect(norm('Grand Theft Auto V (PlayStation®5)'), norm('Grand Theft Auto V'));
    expect(norm('Mafia II'), isNot(norm('Mafia')));
  });
  test('platform names are dropped from titles', () {
    String n(String s) => Game.fromJson({'k': 'x', 'name': s}).name;
    expect(n('It Takes Two PS4 & PS5'), 'It Takes Two');
    expect(n('Red Dead Redemption (PS4 & PS5)'), 'Red Dead Redemption');
    expect(n('GRIS | PS4 & PS5'), 'GRIS');
    expect(n('Hitman'), 'Hitman');
  });

  test('it learns taste from finished games and says why', () {
    expect(v(game('Mafia', crime)).call, Call.buy);
    expect(v(game('Mafia', crime)).because, allOf(contains('Sleeping Dogs'), contains('Grand Theft Auto V')));
    expect(v(game('Red Dead Redemption', western)).because, startsWith('Because you finished Red Dead Redemption 2'));
    expect(v(game('Farm', farm)).call, Call.skip);
  });
  test('a different player gets different picks', () {
    final farmer = Taste.learn([for (final n in ['A', 'B', 'C']) said(n, farm)], everything);
    expect(judge(game('Farm', farm), taste: farmer, owned: {}, wants: {}, prefs: const Prefs(), rates: rates).call, Call.buy);
    expect(judge(game('Mafia', crime), taste: farmer, owned: {}, wants: {}, prefs: const Prefs(), rates: rates).call, Call.skip);
  });
  test('someone new sees loved games until there is a taste to go on', () {
    final r = judge(game('Farm', farm), taste: Taste.learn([], everything), owned: {}, wants: {}, prefs: const Prefs(), rates: rates);
    expect((r.call, r.because), (Call.buy, null));
    expect(Taste.learn([], {}).fits(facts(farm), 'x'), true);
  });
  test('couch co-op is never suggested when ruled out', () {
    final wayOut = game('A Way Out', ['Online Co-Op', 'Co-op', 'Split Screen', 'Story Rich', 'Local Co-Op', 'Crime', 'Open World', 'Singleplayer']);
    expect(v(wayOut, p: const Prefs(wishes: {'Local Co-Op': Wish.never})).call, Call.skip);
    expect(facts(['Multiplayer', 'Shooter', 'War']).onlineOnly, true);
    expect(facts(['Open World', 'Story Rich', 'Western', 'Multiplayer', 'Singleplayer']).onlineOnly, false);
  });
  test('horror goes last and never notifies', () {
    const p = Prefs(limit: 20, wishes: {'Horror': Wish.last});
    final g = game('Scary', [...crime, 'Horror']);
    final r = v(g, p: p);
    expect((r.call, r.later), (Call.buy, true));
    expect(pickNotifications([(g, r)], {}, {}), isEmpty);
    final calm = game('Mafia', crime);
    expect(([(g, r), (calm, v(calm, p: p))]..sort(byAppeal(1))).first.$1.name, 'Mafia');
  });

  test('price limits', () {
    expect(v(game('A', crime, us: 19.99)).call, Call.buy);
    expect(v(game('A', crime, us: 24.99)).call, Call.wait);
    expect(v(game('A', crime, us: 24.99), wants: {'a'}).call, Call.buy);
    expect(v(game('A', crime, us: 39.99), wants: {'a'}).call, Call.wait);
    expect(v(Game(k: 'a', name: 'A', facts: facts(crime), prices: {'us': at(15, 15)})).call, Call.wait, reason: 'full price, even within budget');
  });
  test('owned, unloved and unknown games are skipped', () {
    expect(v(game('Red Dead Redemption 2: Ultimate Edition', western), owned: {norm('Red Dead Redemption 2')}).call, Call.skip);
    expect(v(game('A', crime, pos: 60)).call, Call.skip);
    expect(v(const Game(k: 'a', name: 'A', prices: {'us': Price(now: 5, was: 9, low: 5, url: '')})).call, Call.skip);
  });
  test('India only counts as cheaper once the card cost is known', () {
    const both = Prefs(limit: 20, stores: ['us', 'in']);
    final g = game('A', crime, us: 25, rs: 900);
    expect(v(g, p: both).call, Call.wait);
    expect(v(g, p: const Prefs(limit: 20, stores: ['us', 'in'], extra: 20)).call, Call.buy);
    expect(v(g, p: const Prefs(limit: 20, stores: ['us', 'in'], extra: 200)).call, Call.wait);
    expect(v(game('A', crime, us: null, rs: 900), p: both).call, Call.buy, reason: 'India is the only store that has it');
    expect(v(game('A', crime, us: null, rs: 900)).cost, isNull, reason: 'a store they do not use never counts');
    final rupees = v(game('A', crime, us: null, rs: 900), p: const Prefs(stores: ['in'], limit: 1000));
    expect((rupees.call, rupees.cost), (Call.buy, 900), reason: 'the budget is in their own money');
  });
  test('every sale on a watched game is told once, plus the one best buy', () {
    final dear = game('Dear', farm, us: 50), a = game('A', crime, us: 9), b = game('B', western, us: 9);
    final list = [for (final g in [dear, a, b]) (g, v(g, wants: {'dear'}))];
    final first = pickNotifications(list, {'dear'}, {});
    expect(first.length, 2);
    expect(first.first.$1.k, 'dear', reason: 'watched games count at any price and of any kind');
    expect(pickNotifications(list, {'dear'}, {'dear@50.00'}).length, 1);
    final full = Game(k: 'x', name: 'X', facts: facts(crime), prices: {'us': at(60, 60)});
    expect(pickNotifications([(full, v(full, wants: {'x'}))], {'x'}, {}), isEmpty, reason: 'not on sale');
  });
  test('good means more than one group of reviewers agrees', () {
    const tags = crime;
    double q(Facts f) => quality(f).score;
    const steamOnly = Facts(pos: 90, n: 5000, tags: tags), all = Facts(pos: 90, n: 5000, stars: 4.7, starred: 9000, critics: 88, tags: tags), split = Facts(pos: 90, n: 5000, stars: 3.4, starred: 9000, critics: 58, tags: tags);
    expect(q(all), greaterThan(q(steamOnly)));
    expect((loved(all), loved(split), loved(steamOnly)), (true, false, false));
    expect(q(const Facts(pos: 100, n: 210, tags: tags)), lessThan(q(const Facts(pos: 94, n: 90000, tags: tags))), reason: 'a handful of votes proves little');
    expect(praise(all), 'Loved by PlayStation players, Steam players and critics.');
    expect(praise(const Facts(pos: 95, n: 9000, stars: 3.1, starred: 900, critics: 60)), 'Loved by Steam players.', reason: 'never mentions who disliked it');
  });
  test('players of a game they love, and games they dropped, move the picks', () {
    final f = facts(souls);
    final linked = Taste.learn([...fan, said('Elden Ring', souls, like: ['s0'])], everything), dropped = Taste.learn([...fan, said('Bloodborne', souls, weight: -1)], everything);
    expect(linked.match(everything['s0']!, 's0'), greaterThan(linked.match(everything['s1']!, 's1')));
    expect(dropped.match(f, 'n'), lessThan(taste.match(f, 'n')));
  });
  test('nothing is preferred or limited until the player says so', () {
    const none = Prefs();
    expect((none.wishes.length, none.limit, none.wantLimit), (0, null, null));
    expect(v(game('A', crime, us: 59), p: none).call, Call.buy, reason: 'on sale and no budget set');
    for (final w in Wish.values) {
      final p = Prefs.fromJson(none.withWish('Any Tag At All', Wish.more).withWish('Any Tag At All', w).toJson());
      expect(p.wishes, {'Any Tag At All': w});
    }
    expect(none.withWish('Crime', Wish.never).withWish('Crime', null).wishes, isEmpty);
    final asked = Taste.learn(fan, everything, more: {'Relaxing'});
    expect(asked.match(facts(farm), 'f0'), greaterThan(taste.match(facts(farm), 'f0')));
    expect(v(game('Mafia', crime), p: none.withWish('Open World', Wish.never)).call, Call.skip);
  });
  test('the words under a game depend on who is reading', () {
    final g = facts(['Crime', 'Story Rich', 'Relaxing', 'Casual', 'Singleplayer']);
    final farmer = Taste.learn([for (final n in ['A', 'B', 'C']) said(n, farm)], everything);
    expect(taste.appeal(g), contains('crime'));
    expect(farmer.appeal(g), allOf(contains('relaxing'), isNot(contains('crime'))));
  });
  test('one long list is not ten of the same game', () {
    final list = [for (var i = 1; i < 9; i++) game('Far Cry $i', crime), game('Red Dead Redemption', western)].map((g) => (g, v(g))).toList()..sort(byAppeal(1));
    expect(varied(list, taste, 3).map((e) => e.$1.name), contains('Red Dead Redemption'));
    expect(varied(list, taste, 50).length, 9);
  });
  test('prices read well in every store', () {
    expect([shops['us']!.money(5.99), shops['in']!.money(1999), shops['ie']!.money(1234.5), shops['tr']!.money(1599.6)], ['\$5.99', 'Rs 1,999', '€1,234.50', '1,600 TL']);
  });

  test('tonight plays what is installed and offers something to install', () {
    final mine = [
      MyGame('Warframe', Tag.playing, effort: 0, installed: true),
      MyGame('GTA', Tag.backlog, effort: 1, installed: true),
      MyGame('Bloodborne', Tag.backlog, effort: 2),
      MyGame('Done', Tag.finished, effort: 0, installed: true),
      MyGame('Bad', Tag.dropped, effort: 0, installed: true),
    ];
    for (final e in Energy.values) {
      for (var i = 0; i < 60; i++) {
        final r = pickTonight(e, mine, (_) => null, taste, i);
        expect(['Warframe', 'GTA'], contains(r.play!.name));
        expect(r.play!.effort, lessThanOrEqualTo(e.index));
        expect(r.install?.name, e == Energy.up ? 'Bloodborne' : null);
      }
    }
    expect(pickTonight(Energy.low, [], (_) => null, taste, 1), (play: null, install: null));
  });
  test('a hard game is never sold as a quick go', () {
    expect(effortOf(MyGame('Bloodborne', Tag.backlog), facts(souls)), 2);
    expect(sessions[2], contains('evening'));
  });

  test('version 1 tags move to the new ones', () {
    MyGame old(String tag) => MyGame.fromJson({'name': 'X', 'tag': tag, 'effort': 2, 'goal': 'x', 'installed': true});
    expect([for (final t in ['Playing', 'Want to play', 'Finished', 'Hidden', 'No tag', 'Mine']) old(t).tag], ['Playing', 'Backlog', 'Finished', 'Dropped', 'Dropped', 'Mine']);
    expect(old('Hidden').weight, lessThan(0));
    expect(old('No tag').weight, greaterThan(0), reason: 'undecided is not a dislike');
    final p = Prefs.fromJson({'limit': 20, 'avoid': ['co-op', 'anime', 'sports', 'online'], 'later': ['horror']});
    expect([for (final k in ['Local Co-Op', 'Anime', 'Sports', 'Online only', 'Horror', 'RPG']) p.wishes[k]], [Wish.never, Wish.never, Wish.never, Wish.never, Wish.last, null]);
    expect(Prefs.fromJson({'avoid': ['coop']}).wishes['Split Screen'], Wish.never, reason: 'the name version 1.2 saved');
    expect(Prefs.fromJson(p.toJson()).wishes, p.wishes);
    expect(p.stores, ['us']);
    expect(Prefs.fromJson({'limit': 20, 'indiaExtra': null}).stores, ['us', 'in'], reason: 'the second version had both');
    expect(Prefs.fromJson({'stores': ['gb', 'nowhere']}).stores, ['gb']);
  });

  test('a list copied from anywhere', () {
    final known = {for (final n in ['Hades', 'Celeste', 'Papers, Please', 'Elden Ring', 'Control']) norm(n): Game(k: norm(n), name: n)};
    final r = gamesIn('1. Hades\r\n- Celeste\nPapers, Please\nELDEN RING™ PS4 & PS5\t100%\n12 of 40\nControl, Nothing Real\n', known);
    expect(r.found.values, ['Hades', 'Celeste', 'Papers, Please', 'Elden Ring', 'Control']);
    expect(r.missed, 2); // '12 of 40' and 'Nothing Real'
    expect(gamesIn('', known).found, isEmpty);
  });
  test('a sale that was much cheaper before is worth waiting for', () {
    Price p(double now, List<Object> h) => Price.fromJson({'now': now, 'was': 60, 'url': 'u', 'h': h});
    expect(p(30, [['2026-12-30', 60], ['2027-02-01', 20], ['2027-03-01', 60], ['2027-04-01', 30]]).beenCheaper, true);
    expect(p(22, [['2026-12-30', 20], ['2027-04-01', 22]]).beenCheaper, false);
    expect(p(30, []).beenCheaper, false);
    final kept = Price.fromJson(p(30, [['2026-12-30', 20], ['2027-04-01', 30]]).toJson());
    expect(kept.lowest, (DateTime(2026, 12, 30), 20));
    Call call(Price x) => judge(Game(k: 'a', name: 'A', prices: {'us': x}), taste: Taste.learn(const [], const {}), owned: {}, wants: {'a'}, prefs: const Prefs(), rates: {'us': 1}).call;
    expect(call(kept), Call.wait);
    expect(call(p(30, [['2026-12-30', 60], ['2027-04-01', 30]])), Call.buy);
  });
  test('search copes with initials, half names and typos', () {
    final games = [for (final n in ['Elden Ring Nightreign', 'Elden Ring', 'Grand Theft Auto V', 'God of War', 'Ring Fit', 'Hades']) Game(k: norm(n), name: n)];
    List<String> find(String q) => [for (final g in matching(q, games)) g.name];
    expect(find('elden ring'), ['Elden Ring', 'Elden Ring Nightreign']);
    expect(find('eldn ring'), ['Elden Ring', 'Elden Ring Nightreign']);
    expect(find('gta'), ['Grand Theft Auto V']);
    expect(find('gow'), ['God of War']);
    expect(find('ring'), ['Ring Fit', 'Elden Ring Nightreign', 'Elden Ring']);
    expect(find('hadse'), isEmpty);
    expect(find('zzqqxx'), isEmpty);
    expect(find('  '), isEmpty);
  });
}
