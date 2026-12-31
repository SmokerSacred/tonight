import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tonight/logic.dart';
import 'package:tonight/sony.dart';
import 'package:tonight/store.dart';

const state = '{"mine":[{"name":"Warframe","tag":"Playing","installed":true},{"name":"Mafia II","tag":"Finished"},{"name":"Nope","tag":"Hidden"}]}';

const about = '{"games":[{"k":"mafia","name":"Mafia","f":{"pos":93,"n":60000,"h":11,"tags":["Crime","Story Rich"],"id":1}},{"k":"hidden gem","name":"Hidden Gem"}]}';
const prices = '{"currency":"USD","perDollar":1,"updated":"2026-12-30T10:00:00.000Z","prices":{"mafia":{"now":5.99,"was":39.99,"low":5.99,"url":"u"}}}';
String found(String name, String now) => jsonEncode({'data': {'universalSearch': {'results': [
          {'id': 'X1', 'name': '$name Season Pass', 'localizedStoreDisplayClassification': 'Season Pass', 'price': {'basePrice': r'$1.00'}},
          {'id': 'X2', 'name': name, 'localizedStoreDisplayClassification': 'Full Game', 'platforms': ['PS5'], 'media': [{'role': 'MASTER', 'url': 'https://image.api.playstation.com/x.png'}], 'price': {'basePrice': r'$40.00', 'discountedPrice': now}},
        ]}}});
MockClient list([String games = about]) => MockClient((r) async => http.Response(r.url.path.endsWith('games.json') ? games : prices, 200));

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({'state': state});
    Store.cache = Directory.systemTemp.createTempSync('tonight-test');
  });
  tearDown(() => Store.cache.deleteSync(recursive: true));

  test('only downloads what changed, and says when a new version is out', () async {
    var sent = 0, newest = 'version: 9.9.9+999';
    final client = MockClient((r) async {
      if (r.url.path.endsWith('pubspec.yaml')) return http.Response('name: tonight\n$newest\n', 200);
      final tag = r.url.path.endsWith('games.json') ? 'g1' : 'p1';
      if (r.headers['if-none-match'] == tag) return http.Response('', 304);
      sent++;
      return http.Response(tag == 'g1' ? about : prices, 200, headers: {'etag': tag});
    });
    await (await Store.open()).refresh(client);
    expect(sent, 2);
    final again = await Store.open();
    expect(again.games, hasLength(2));
    newest = 'version: 1.0.0+$build';
    await again.refresh(client);
    expect((sent, again.problem, again.newer, again.judged().single.$2.cost), (2, null, false, 5.99));
    Store.cache.listSync().forEach((f) => f.deleteSync()); // Android cleared it
    final cleared = await Store.open();
    expect(cleared.games, isEmpty);
    newest = 'version: 9.9.9+999';
    await cleared.refresh(client);
    expect((sent, cleared.games.length, cleared.newer), (4, 2, true));
  });
  test('the app knows its own version', () => expect(File('pubspec.yaml').readAsStringSync(), contains('+$build\n')));

  test('tags survive a restart', () async {
    final a = await Store.open();
    a.mine.first.tag = 'My own tag';
    await a.save();
    expect((await Store.open()).mine.first.tag, 'My own tag');
  });
  test('offline or broken data keeps the saved prices', () async {
    final s = await Store.open();
    await s.refresh(list());
    expect(s.games.length, 2);
    await s.refresh(MockClient((_) async => throw http.ClientException('offline')));
    expect((s.games.length, s.problem != null), (2, true));
    await s.refresh(MockClient((_) async => http.Response('<html>', 200)));
    expect((s.games.length, s.problem != null), (2, true));
    expect((await Store.open()).judged().single.$2.cost, 5.99);
  });
  test('a bad import changes nothing, a good one restores', () async {
    final s = await Store.open();
    final backup = s.export();
    s.mine.removeRange(1, s.mine.length);
    expect(await s.import('hello'), false);
    expect(await s.import(jsonEncode({'mine': [{'name': 'x'}]})), false);
    expect(s.mine.length, 1);
    expect(await s.import(backup), true);
    expect(s.mine.length, 3);
  });
  test('looking up a game that is not on sale', () async {
    final c = MockClient((r) async => http.Response(
        r.url.host == 'steamspy.com' ? '{"positive":95,"negative":5,"median_forever":600,"tags":{"Story Rich":9}}' : '{"items":[{"id":1,"name":"Other"},{"id":2,"name":"Mafia"}]}', 200));
    final g = await lookUp('mafia', client: c);
    expect((g!.name, g.facts!.pos, g.facts!.hours), ('Mafia', 95, 10));
    expect(await lookUp('zzz', client: MockClient((_) async => http.Response('{"items":[]}', 200))), isNull);
  });
  test('someone new starts with an empty list', () async {
    SharedPreferences.setMockInitialValues({});
    expect((await Store.open()).mine, isEmpty);
  });
  test('it learns covers and types once, survives being offline, and remembers', () async {
    final s = await Store.open();
    var calls = 0;
    await s.learn(MockClient((_) async => throw http.ClientException('offline')), Duration.zero);
    expect(s.library, isEmpty);
    final c = MockClient((r) async {
      calls++;
      if (r.url.host == 'steamspy.com') return http.Response('{"positive":95,"negative":5,"median_forever":600,"tags":{"Shooter":9}}', 200);
      if (r.url.host.contains('playstation')) return http.Response(r.url.query.contains('Warframe') ? found('Warframe', 'Free') : '{"data":{"universalSearch":{"results":[]}}}', 200);
      return http.Response(r.url.queryParameters['term']!.toLowerCase().contains('warframe') ? '{"items":[{"id":230410,"name":"Warframe","tiny_image":"https://x/capsule_231x87.jpg"}]}' : '{"items":[{"id":2,"name":"Something else"}]}', 200);
    });
    await s.learn(c, Duration.zero);
    expect(s.factsOf(s.mine.first)!.tags, ['Shooter']);
    expect(s.covers('warframe').first, startsWith('https://image.api.playstation.com/x.png'));
    expect(s.covers('warframe')[1], contains('230410'));
    expect(s.factsOf(s.mine[1]), isNull, reason: 'a near miss is not the same game');
    final before = calls;
    await (await Store.open()).learn(c, Duration.zero);
    expect(calls, before);
  });
  test('dismissed games disappear', () async {
    final s = await Store.open();
    await s.refresh(list());
    expect(s.judged().single.$2.call, Call.buy);
    s.dismiss(s.byKey['mafia']!);
    expect(s.judged(), isEmpty);
  });
  test('a watched game the list does not have is priced by asking the store', () async {
    final s = await Store.open();
    final c = MockClient((r) async => r.url.host.contains('playstation') ? http.Response(found('Where Winds Meet', r'$12.00'), 200) : r.url.host.contains('steam') ? http.Response('{"items":[]}', 200) : list().get(r.url));
    await s.refresh(c);
    final g = (await findGame('where winds meet', s, client: c))!;
    expect((g.name, g.prices['us']!.now, g.prices['us']!.was), ('Where Winds Meet', 12, 40));
    s.watch(g);
    final again = await Store.open();
    expect(again.watched().single.$2.cost, 12);
    expect(pickNotifications(again.judged(), again.wants, {}).first.$1.name, 'Where Winds Meet');
    s.watch(g);
    expect(s.watched(), isEmpty);
  });
  test('moving store turns the budget into its own money', () async {
    final s = await Store.open();
    s.prefs = const Prefs(stores: ['us', 'in'], limit: 20);
    final c = MockClient((r) async => http.Response(r.url.path.endsWith('games.json') ? about : r.url.path.endsWith('gb.json') ? prices.replaceFirst('"perDollar":1', '"perDollar":0.8') : prices, 200));
    await s.refresh(c);
    await s.moveTo('gb', c);
    expect((s.prefs.stores.join(','), s.prefs.limit, s.prefs.wantLimit), ('gb,in', 16, null));
  });
  test('the kinds offered are whatever the games are', () async {
    final s = await Store.open();
    expect(s.kinds().others, isEmpty);
    await s.refresh(list());
    expect(s.kinds().others, ['Crime', 'Story Rich', 'Online only'].where((k) => k != 'Online only'));
  });
  test('a renamed game still gets its cover, a different one does not lend its own', () {
    Game g(String n) => Game(k: norm(n), name: n, img: n);
    expect(coverFor('Where Winds Meet: Beyond', [g('Other'), g('Where Winds Meet (F2P)')]), 'Where Winds Meet (F2P)');
    expect(coverFor("Assassin's Creed IV: Black Flag", [g("Assassin's Creed Rogue"), g("Assassin's Creed Valhalla")]), isNull);
    expect(coverFor('Mafia', [g('Mafia (Trilogy)'), g('Mafia')]), 'Mafia');
  });
  test('store prices', () {
    expect([for (final x in [r'$48.99', 'Rs 4,199', 'R 1,299.95', '3.999,00 TL', 'Free', null]) readPrice(x)], [48.99, 4199, 1299.95, 3999, null, null]);
  });
}
