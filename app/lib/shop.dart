import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'logic.dart';
import 'look.dart';
import 'store.dart';

class LookOutScreen extends StatelessWidget {
  const LookOutScreen(this.store, {super.key});
  final Store store;
  @override
  Widget build(BuildContext context) {
    final all = store.lookOut();
    return _Page(store: store, title: 'Look out for', intro: store.taste.known ? 'Highly rated games that match what you play.' : 'Highly rated games. Add a few you finished and these will match your taste.', groups: [
      ('Keeping an eye on', store.watched()),
      ('Worth buying now', all.where((e) => e.$2.call == Call.buy).toList()),
      ('Wait for a better price', all.where((e) => e.$2.call != Call.buy).toList()),
    ]);
  }
}

class DealsScreen extends StatefulWidget {
  const DealsScreen(this.store, {super.key});
  final Store store;
  @override
  State<DealsScreen> createState() => _DealsScreenState();
}

class _DealsScreenState extends State<DealsScreen> {
  final box = TextEditingController();
  String query = '';
  bool looking = false;
  String? message;

  Future<void> _lookUp() async {
    setState(() {
      looking = true;
      message = null;
    });
    try {
      final g = await findGame(query.trim(), widget.store);
      if (!mounted) return;
      g == null ? message = 'No game found with that name. Check the spelling.' : showGame(context, widget.store, g);
    } catch (_) {
      message = 'Could not look that up. Check your internet and try again.';
    }
    if (mounted) setState(() => looking = false);
  }

  @override
  void dispose() {
    box.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final judged = widget.store.judged();
    final q = norm(query);
    final search = query.trim().isNotEmpty;
    final shown = {...widget.store.wants, for (final e in widget.store.lookOut()) e.$1.k};
    final list = search ? judged.where((e) => e.$1.k.contains(q)).toList() : judged.where((e) => !shown.contains(e.$1.k) && e.$1.onSale).toList();
    final field = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TextField(
        controller: box,
        onChanged: (v) => setState(() {
          query = v;
          message = null;
        }),
        onSubmitted: (_) => search && !looking ? _lookUp() : null,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
            labelText: 'Should I buy this?',
            hintText: 'Type a game',
            prefixIcon: const Icon(Icons.search),
            border: const OutlineInputBorder(),
            suffixIcon: search
                ? IconButton(
                    tooltip: 'Clear',
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(() {
                          box.clear();
                          query = '';
                          message = null;
                        }))
                : null),
      ),
      if (search) ...[
        const SizedBox(height: 10),
        OutlinedButton(onPressed: looking ? null : _lookUp, child: Text(looking ? 'Checking the store' : 'Check the store for "${query.trim()}"')),
        if (message != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(message!)),
      ],
    ]);
    return _Page(
        store: widget.store,
        title: 'Deals',
        intro: 'More from the sale that suits you.',
        top: field,
        groups: search
            ? [('Found', list.take(30).toList())]
            : [('Worth buying now', list.where((e) => e.$2.call == Call.buy).take(40).toList()), ('Good, but over your limit', list.where((e) => e.$2.call == Call.wait).take(20).toList())]);
  }
}

class _Page extends StatelessWidget {
  const _Page({required this.store, required this.title, required this.intro, required this.groups, this.top});
  final Store store;
  final String title, intro;
  final List<(String, List<Judged>)> groups;
  final Widget? top;
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final at = store.updated?.toLocal();
    final old = at != null && DateTime.now().difference(at).inDays >= 3;
    final rows = <Widget Function()>[
      () => Text(title, style: t.headlineMedium),
      () => Padding(padding: const EdgeInsets.only(top: 6, bottom: 14), child: Text(at == null ? intro : '$intro Prices from ${day(at)}${old ? ', so check the store before you buy' : ''}.', style: t.bodyMedium!.copyWith(color: Shade.soft))),
      if (top != null) () => Padding(padding: const EdgeInsets.only(bottom: 12), child: top),
      if (store.problem != null) () => Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(store.problem!, style: t.bodyMedium!.copyWith(color: Shade.wait))),
      if (store.loading && store.games.isEmpty) () => const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())),
      for (final (name, list) in groups)
        if (list.isNotEmpty) ...[
          () => Padding(padding: const EdgeInsets.only(top: 14, bottom: 4), child: Text(name, style: t.titleLarge)),
          for (final e in list) () => GameRow(store, e),
        ],
      if (store.games.isNotEmpty && groups.every((g) => g.$2.isEmpty)) () => Padding(padding: const EdgeInsets.only(top: 20), child: Text('Nothing here right now.', style: t.bodyLarge)),
    ];
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: store.refresh,
        child: ListView.builder(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(20, 28, 20, 24), itemCount: rows.length, itemBuilder: (_, i) => rows[i]()),
      ),
    );
  }
}

class GameRow extends StatelessWidget {
  const GameRow(this.store, this.entry, {super.key});
  final Store store;
  final Judged entry;
  @override
  Widget build(BuildContext context) {
    final (g, v) = entry;
    final t = Theme.of(context).textTheme;
    return InkWell(
      onTap: () => showGame(context, store, g),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Cover(store.covers(g.k), g.name, width: 84, height: 84),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(g.name, style: t.titleMedium),
              const SizedBox(height: 2),
              Text.rich(TextSpan(children: [
                TextSpan(text: v.call.word, style: TextStyle(color: v.call.color, fontWeight: FontWeight.w800)),
                for (final (i, s) in store.prefs.stores.indexed)
                  if (g.prices[s] case final x?) TextSpan(text: '  ${shops[s]!.money(x.now)}', style: i == 0 ? const TextStyle(fontWeight: FontWeight.w600) : const TextStyle(color: Shade.soft)),
              ])),
              const SizedBox(height: 4),
              if (v.because != null) Text(v.because!, style: t.bodyMedium!.copyWith(fontWeight: FontWeight.w600)),
              Text(v.appeal ?? v.reason, style: t.bodyMedium!.copyWith(color: Shade.soft), maxLines: 3, overflow: TextOverflow.ellipsis),
            ]),
          ),
        ]),
      ),
    );
  }
}

Future<void> _open(BuildContext context, String url) async {
  final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication).catchError((_) => false);
  if (!ok && context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not open your browser.')));
}

void showGame(BuildContext context, Store store, Game g) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheet) => ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final v = store.judgeOne(g);
          final t = Theme.of(context).textTheme;
          final search = Uri.encodeComponent(g.name);
          final main = store.prefs.shop, watching = store.wants.contains(g.k);
          Widget shop(String code) {
            final (s, p) = (shops[code]!, g.prices[code]);
            return Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(p == null ? '${s.name}: price not known' : '${s.name}: ${s.money(p.now)}', style: t.titleMedium),
                    if (p != null)
                      Text(
                          [
                            if (p.onSale) p.ends == null ? 'on sale, was ${s.money(p.was)}' : 'on sale until ${day(p.ends!)}, was ${s.money(p.was)}' else 'full price',
                            if (p.low < p.now) 'has been ${s.money(p.low)}',
                            if (p.ps4) 'PS4 version',
                            if (code == v.store && code != store.prefs.main) 'about ${main.money(v.cost!)}${store.prefs.extra == null ? ' before' : ' with'} card costs',
                          ].join(', '),
                          style: t.bodyMedium!.copyWith(color: Shade.soft)),
                  ]),
                ),
                const SizedBox(width: 10),
                OutlinedButton(onPressed: () => _open(context, p?.url ?? 'https://store.playstation.com/en-$code/search/$search'), child: const Text('Open store')),
              ]),
            );
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Cover([...store.covers(g.k), if (g.img != null) g.img!], g.name, width: 96, height: 96),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(g.name, style: t.titleLarge),
                    Text(v.cost == null && v.call == Call.wait ? 'Good fit' : v.call.word, style: t.headlineMedium!.copyWith(color: v.call.color, fontWeight: FontWeight.w800)),
                  ]),
                ),
              ]),
              const SizedBox(height: 14),
              if (v.because != null) Text(v.because!, style: t.titleMedium),
              if (v.appeal != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(v.appeal!, style: t.bodyLarge)),
              Padding(padding: const EdgeInsets.only(top: 8), child: Text(v.reason, style: t.bodyLarge!.copyWith(color: v.appeal == null ? null : Shade.soft))),
              if (g.facts case final f? when v.call != Call.skip) ...[
                if (praise(f) case final p? when p != v.reason) Padding(padding: const EdgeInsets.only(top: 8), child: Text(p, style: t.bodyLarge)),
                if (store.prefs.last(f)) Padding(padding: const EdgeInsets.only(top: 6), child: Text('A kind you asked to see last.', style: t.bodyMedium!.copyWith(color: Shade.wait))),
              ],
              for (final s in store.prefs.stores) shop(s),
              const SizedBox(height: 20),
              if (!store.owned.contains(g.k)) ...[
                Wrap(spacing: 10, runSpacing: 10, children: [
                  FilledButton.icon(onPressed: () => store.watch(g), icon: Icon(watching ? Icons.notifications_off_outlined : Icons.notifications_active_outlined, size: 20), label: Text(watching ? 'Stop watching' : 'Tell me when it is on sale')),
                  OutlinedButton(
                      onPressed: () {
                        store.addNamed([g.name], Tag.backlog);
                        Navigator.pop(sheet);
                      },
                      child: const Text('I have it')),
                  OutlinedButton(
                      onPressed: () {
                        store.dismiss(g);
                        Navigator.pop(sheet);
                      },
                      child: const Text('Not interested')),
                ]),
              ],
            ]),
          );
        },
      ),
    );
