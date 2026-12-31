import 'package:flutter/material.dart';

import 'package:url_launcher/url_launcher.dart';

import 'daily.dart';
import 'look.dart';
import 'my_games.dart';
import 'shop.dart';
import 'store.dart';
import 'tonight.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = await Store.open();
  runApp(TonightApp(store));
  store.refresh().then((_) => store.learn());
  startDailyCheck();
}

class TonightApp extends StatelessWidget {
  const TonightApp(this.store, {super.key});
  final Store store;
  @override
  Widget build(BuildContext context) => MaterialApp(title: 'Tonight', debugShowCheckedModeBanner: false, theme: theme(), home: Shell(store));
}

class Shell extends StatefulWidget {
  const Shell(this.store, {super.key});
  final Store store;
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int tab = 0;
  late final AppLifecycleListener _back;

  @override
  void initState() {
    super.initState();
    _back = AppLifecycleListener(onResume: widget.store.refreshIfOld);
  }

  @override
  void dispose() {
    _back.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: widget.store,
        builder: (context, _) => Scaffold(
          persistentFooterButtons: widget.store.newer
              ? [TextButton(onPressed: () => launchUrl(Uri.parse('$pageUrl/releases/latest/download/Tonight.apk'), mode: LaunchMode.externalApplication), child: const Text('A new version of Tonight is out. Download it'))]
              : null,
          body: IndexedStack(index: tab, children: [TonightScreen(widget.store), LookOutScreen(widget.store), DealsScreen(widget.store), MyGamesScreen(widget.store)]),
          bottomNavigationBar: widget.store.mine.isEmpty && tab == 0 ? null : NavigationBar(selectedIndex: tab, onDestinationSelected: (i) => setState(() => tab = i), destinations: const [
            NavigationDestination(icon: Icon(Icons.sports_esports_outlined), selectedIcon: Icon(Icons.sports_esports), label: 'Tonight'),
            NavigationDestination(icon: Icon(Icons.visibility_outlined), selectedIcon: Icon(Icons.visibility), label: 'Look out for'),
            NavigationDestination(icon: Icon(Icons.sell_outlined), selectedIcon: Icon(Icons.sell), label: 'Deals'),
            NavigationDestination(icon: Icon(Icons.shelves), label: 'My games'),
          ]),
        ),
      );
}
