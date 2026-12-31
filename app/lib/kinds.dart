import 'package:flutter/material.dart';

import 'logic.dart';
import 'look.dart';
import 'store.dart';

String kindsSummary(Prefs p) => p.wishes.isEmpty
    ? 'Tonight decides from your games'
    : [for (final w in Wish.values) if (p.wishes.values.contains(w)) '${w.label}: ${[for (final e in p.wishes.entries) if (e.value == w) e.key].join(', ')}'].join('. ');

/// Every kind of game there is in the list, each with the player's own say. Nothing is chosen until they choose it.
class KindsScreen extends StatefulWidget {
  const KindsScreen(this.store, {super.key});
  final Store store;
  @override
  State<KindsScreen> createState() => _KindsScreenState();
}

class _KindsScreenState extends State<KindsScreen> {
  static const _looks = {Wish.more: (Icons.favorite, Shade.buy), Wish.last: (Icons.arrow_downward, Shade.wait), Wish.never: (Icons.block, Shade.soft)};
  String query = '';
  bool all = false;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Kinds of games'), backgroundColor: Shade.room),
      body: ListenableBuilder(
        listenable: widget.store,
        builder: (context, _) {
          final (:yours, :others) = widget.store.kinds();
          final wishes = widget.store.prefs.wishes.keys.toList();
          bool found(String k) => k.toLowerCase().contains(query.trim().toLowerCase());
          final rest = [for (final k in others) if (!wishes.contains(k) && found(k)) k];
          return ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 32), children: [
            Text('Tonight already learns this from your games. Tap a kind only if you want to see more of it, see it last, or never see it.', style: t.bodyMedium!.copyWith(color: Shade.soft)),
            const SizedBox(height: 14),
            TextField(onChanged: (v) => setState(() => query = v), decoration: const InputDecoration(hintText: 'Search kinds', prefixIcon: Icon(Icons.search), border: OutlineInputBorder())),
            for (final (title, list) in [
              ('Your choices', wishes.where(found).toList()),
              ('In your games', [for (final k in yours) if (!wishes.contains(k) && found(k)) k]),
              ('All kinds', all || query.isNotEmpty ? rest : rest.take(40).toList()),
            ])
              if (list.isNotEmpty) ...[
                Padding(padding: const EdgeInsets.only(top: 22, bottom: 8), child: Text(title, style: t.titleLarge)),
                Wrap(spacing: 8, runSpacing: 4, children: [for (final k in list) _chip(k)]),
              ],
            if (!all && query.isEmpty && rest.length > 40)
              Align(alignment: Alignment.centerLeft, child: TextButton(onPressed: () => setState(() => all = true), child: Text('Show ${rest.length - 40} more'))),
          ]);
        },
      ),
    );
  }

  Widget _chip(String k) {
    final store = widget.store, wish = store.prefs.wishes[k], look = _looks[wish];
    return MenuAnchor(
      key: ValueKey(k),
      menuChildren: [
        for (final w in <Wish?>[null, ...Wish.values])
          MenuItemButton(
              leadingIcon: Icon(_looks[w]?.$1 ?? Icons.auto_awesome, size: 20, color: _looks[w]?.$2),
              trailingIcon: w == wish ? const Icon(Icons.check, size: 20) : null,
              onPressed: () {
                store.prefs = store.prefs.withWish(k, w);
                store.save();
              },
              child: Text(w?.label ?? 'Let Tonight decide')),
      ],
      builder: (_, menu, _) => FilterChip(
          label: Text(k),
          avatar: look == null ? null : Icon(look.$1, size: 18, color: look.$2),
          tooltip: wish?.label,
          selected: wish != null,
          showCheckmark: false,
          onSelected: (_) => menu.isOpen ? menu.close() : menu.open()),
    );
  }
}
