// Pictures of the real screens with the real price list. Run: SHOTS=folder flutter test test/shots_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tonight/logic.dart';
import 'package:tonight/main.dart';
import 'package:tonight/shop.dart';
import 'package:tonight/store.dart';

void main() {
  final out = Platform.environment['SHOTS'];
  setUpAll(() async {
    Store.cache = Directory.systemTemp.createTempSync('tonight-shots');
    final icons = File('${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    for (final (name, f) in [('Bricolage', File('assets/Bricolage.ttf')), ('MaterialIcons', icons)]) {
      await (FontLoader(name)..addFont(f.readAsBytes().then((b) => ByteData.sublistView(b)))).load();
    }
  });
  testWidgets('someone new can start by tapping covers', (t) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(1080, 2280);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final store = (await t.runAsync(Store.open))!;
    final from = Platform.environment['PRICES'] ?? '../prices';
    final client = MockClient((r) async => http.Response.bytes(File('$from/${r.url.path.split('/main/').last}').readAsBytesSync(), 200));
    await t.runAsync(() => store.refresh(client));
    final key = GlobalKey();
    await t.pumpWidget(RepaintBoundary(key: key, child: TonightApp(store)));
    await t.pumpAndSettle();
    Future<void> snap(String name) async {
      if (out == null) return;
      await t.runAsync(() async {
        final img = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 1.5);
        File('$out/$name.png').writeAsBytesSync((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
      });
    }

    Future<void> tapGame(String name) async {
      await t.enterText(find.byType(TextField).last, name);
      await t.pumpAndSettle();
      await t.tap(find.bySemanticsLabel(RegExp(name)).last);
      await t.pumpAndSettle();
    }

    Future<void> press(String words) async {
      await t.tap(find.text(words));
      await t.pumpAndSettle();
    }

    await snap('0-welcome');
    await press('Next');
    expect(find.text('What are you playing now?'), findsOneWidget);
    await snap('0-playing');
    await press('Skip');
    await press('Skip');
    expect(find.text('Which games did you love?'), findsOneWidget);
    await press('Pick at least one game to start');
    expect(store.mine, isEmpty);
    await t.tap(find.byTooltip('Back'));
    await t.pumpAndSettle();
    await t.binding.handlePopRoute(); // the phone's own back button
    await t.pumpAndSettle();
    expect(find.text('What are you playing now?'), findsOneWidget);
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async => c.method == 'Clipboard.getData' ? {'text': '1. Hades II\nElden Ring™ PS4 & PS5\n42 Trophies'} : null);
    await press('Paste a list');
    await snap('0-paste');
    await press('Paste');
    expect(store.problem, null);
    expect(find.byType(InputChip), findsNWidgets(2));
    expect(find.textContaining('Ticked 2 games'), findsOneWidget);
    for (var i = 0; i < 2; i++) {
      await t.tap(find.byTooltip('Remove').first);
      await t.pumpAndSettle();
    }
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).last, 'stardew valley');
    await t.pumpAndSettle();
    expect(find.bySemanticsLabel('Stardew Valley'), findsOneWidget); // on the list, but without ratings
    await tapGame('Hades');
    await press('Next (1 picked)');
    await press('Skip');
    await tapGame('Hades');
    await tapGame('Celeste');
    await snap('0-loved');
    await t.enterText(find.byType(TextField).last, 'witcher');
    await t.pumpAndSettle();
    await snap('0-search');
    expect(find.bySemanticsLabel(RegExp('Witcher 3')), findsWidgets);
    await press('Show me what to play');
    expect([for (final g in store.mine) (g.name.split(' ').first, g.tag, g.installed, g.feel)],
        [('Hades', Tag.playing, true, Feel.loved), ('Celeste', Tag.finished, false, Feel.loved)]);
    expect(find.text('Look out for'), findsWidgets);
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(seconds: 2)); // let the cover look-ups give up
    }
  });
  testWidgets('every screen fits a small phone without overflowing', (t) async {
    final saved = File('../my-backup.json'); // the owner's own list, not in the repo
    SharedPreferences.setMockInitialValues({'state': saved.existsSync() ? saved.readAsStringSync() : '{"mine":[{"name":"Warframe","tag":"Playing","installed":true,"effort":0}]}'});
    t.view.physicalSize = const Size(1080, 2280);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final store = (await t.runAsync(Store.open))!;
    final from = Platform.environment['PRICES'] ?? '../prices';
    await t.runAsync(() => store.refresh(MockClient((r) async => http.Response.bytes(File('$from/${r.url.path.split('/main/').last}').readAsBytesSync(), 200))));
    final key = GlobalKey();
    await t.pumpWidget(RepaintBoundary(key: key, child: TonightApp(store)));
    Future<void> shot(String name) async {
      await t.pumpAndSettle();
      if (out == null) return;
      await t.runAsync(() async {
        final img = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 1.5);
        File('$out/$name.png').writeAsBytesSync((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
      });
    }

    await shot('1-open');
    await t.tap(find.text('Low').first);
    await shot('2-low');
    await t.tap(find.text('Up for it').first);
    await shot('3-up');
    await t.tap(find.text('Look out for'));
    await shot('4-look');
    await t.tap(find.byType(GameRow).first);
    await shot('5-game');
    t.state<NavigatorState>(find.byType(Navigator).first).pop();
    await t.pumpAndSettle();
    await t.tap(find.text('Deals'));
    await shot('6-deals');
    await t.tap(find.text('My games').last);
    await shot('7-mine');
    await t.tap(find.text('Warframe').last);
    await shot('8-edit');
    t.state<NavigatorState>(find.byType(Navigator).first).pop();
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Settings'));
    await shot('9-settings');
    await t.ensureVisible(find.text('Kinds of games'));
    await t.pumpAndSettle();
    await t.tap(find.text('Kinds of games'));
    await shot('10-kinds');
    await t.tap(find.text('Open World').first);
    await shot('11-kinds-menu');
    await t.tap(find.text('Show me more'));
    await t.pumpAndSettle();
    expect(store.prefs.wishes['Open World'], Wish.more);
  });
}
