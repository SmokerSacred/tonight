import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:workmanager/workmanager.dart';

import 'logic.dart';
import 'store.dart';

final _notes = FlutterLocalNotificationsPlugin();

Future<void> _init() => _notes.initialize(settings: const InitializationSettings(android: AndroidInitializationSettings('@drawable/ic_note')));

@pragma('vm:entry-point')
void dailyCheck() => Workmanager().executeTask((_, _) async {
      WidgetsFlutterBinding.ensureInitialized();
      final store = await Store.open();
      await store.refresh();
      if (store.problem != null) return false; // Android tries again later
      final news = pickNotifications(store.judged(), store.wants, store.notified);
      if (news.isNotEmpty) await _init();
      for (final (game, verdict) in news) {
        final watched = store.wants.contains(game.k), price = store.prefs.shop.money(verdict.cost!);
        final body = watched ? 'You are keeping an eye on this one.${verdict.call == Call.buy ? '' : ' It is over what you set, or has been cheaper before.'}' : [?verdict.because, verdict.appeal ?? verdict.reason].join(' ');
        await _notes.show(
            id: game.k.hashCode & 0x7fffffff,
            title: watched ? 'On sale: ${game.name}, $price' : 'Worth buying: ${game.name}, $price',
            body: body,
            notificationDetails: NotificationDetails(
                android: watched
                    ? AndroidNotificationDetails('watched', 'Games you are watching', channelDescription: 'When one goes on sale', styleInformation: BigTextStyleInformation(body))
                    : AndroidNotificationDetails('buys', 'Games worth buying', channelDescription: 'At most one a day', styleInformation: BigTextStyleInformation(body))));
        await store.markNotified(notifyKey(game, verdict));
      }
      return true;
    });

/// Check twice a day in the background. Android picks the exact time.
Future<void> startDailyCheck() async {
  if (kIsWeb) return;
  await _init();
  await _notes.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission();
  await Workmanager().initialize(dailyCheck);
  await Workmanager().registerPeriodicTask('daily-prices', 'daily-prices',
      frequency: const Duration(hours: 12),
      constraints: Constraints(networkType: NetworkType.connected),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.update);
}
