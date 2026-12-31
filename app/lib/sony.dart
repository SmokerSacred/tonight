import 'dart:convert';

import 'package:http/http.dart' as http;

import 'logic.dart';

/// The PlayStation Store's own search, for games the daily list does not cover. [store] is 'us', 'in'...
/// The long code names the request, the same one the store's search page makes.
Future<List<Game>> searchStore(String name, String store, {http.Client? client}) async {
  final r = await (client?.get ?? http.get)(
      Uri.https('web.np.playstation.com', '/api/graphql/v1/op', {
        'operationName': 'getSearchResults',
        'variables': jsonEncode({'countryCode': store.toUpperCase(), 'languageCode': 'en', 'nextCursor': '', 'pageOffset': 0, 'pageSize': 24, 'searchTerm': name}),
        'extensions': '{"persistedQuery":{"version":1,"sha256Hash":"4df6284f982e57bec70f23c77e2c219dc792eb19af7fb3d3a81767aa3f1958aa"}}',
      }),
      headers: {'content-type': 'application/json', 'x-psn-store-locale-override': 'en-${store.toUpperCase()}'}).timeout(const Duration(seconds: 20));
  if (r.statusCode != 200) throw http.ClientException('Status ${r.statusCode}');
  final results = ((jsonDecode(utf8.decode(r.bodyBytes)) as Map)['data'] as Map?)?['universalSearch']?['results'] as List?;
  if (results == null) throw http.ClientException('The store sent nothing back');
  final out = <String, Game>{};
  for (final p in results.cast<Map<String, dynamic>>()) {
    if (!const {'Full Game', 'Game Bundle', 'Premium Edition'}.contains(p['localizedStoreDisplayClassification'])) continue;
    final title = p['name'] as String, k = norm(title), cost = p['price'] as Map?;
    final was = readPrice(cost?['basePrice'] as String?), sale = cost?['isTiedToSubscription'] == true ? null : readPrice(cost?['discountedPrice'] as String?);
    final media = (p['media'] as List? ?? const []).cast<Map<String, dynamic>>();
    final art = [for (final role in const ['MASTER', 'GAMEHUB_COVER_ART', 'EDITION_KEY_ART']) for (final m in media) if (m['role'] == role) m['url'] as String].firstOrNull;
    final price = was == null
        ? null
        : Price(now: sale ?? was, was: was, low: sale ?? was, url: 'https://store.playstation.com/en-$store/product/${p['id']}', ps4: !(p['platforms'] as List? ?? const []).contains('PS5'));
    final before = out[k]?.prices[store];
    if (out.containsKey(k) && (price == null || (before != null && before.now <= price.now))) continue;
    out[k] = Game(k: k, name: title.replaceAll(RegExp('[™®©]'), '').trim(), img: out[k]?.img ?? art, prices: {store: ?price}, free: price == null && (cost?['isFree'] == true || cost?['basePrice'] == 'Free'));
  }
  return out.values.toList();
}

/// '\$48.99', 'Rs 4,199', '3.999,00 TL'. Two digits after the last mark are cents. Kept in step with price() in prices/lib.mjs.
double? readPrice(String? s) {
  final t = (s ?? '').replaceAll(RegExp(r'[^\d.,]'), '').replaceAll(RegExp(r'^[.,]+|[.,]+$'), '');
  if (t.isEmpty) return null;
  final cents = RegExp(r'[.,](\d{2})$').firstMatch(t);
  return double.parse('${t.substring(0, cents?.start).replaceAll(RegExp('[.,]'), '')}${cents == null ? '' : '.${cents[1]}'}');
}

/// The cover for a game among the store's results. 'Where Winds Meet: Beyond' may use the one of 'Where Winds Meet (F2P)'.
String? coverFor(String name, List<Game> found) {
  final k = norm(name), main = norm(name.split(RegExp(r'[:(]| - ')).first);
  return (found.where((g) => g.k == k).firstOrNull ?? found.where((g) => norm(g.name.replaceAll(RegExp(r'\(.*?\)'), '')) == main).firstOrNull)?.img;
}
