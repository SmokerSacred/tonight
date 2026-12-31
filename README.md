# Tonight

**You own more games than you'll ever finish, and there's always another sale. Tonight helps with both: it picks something from the games you already have, and tells you honestly whether a new one is worth your money.**

An Android app for PlayStation players. Free, no ads, no account, and it never asks for your PlayStation password.

**[Download for Android](https://github.com/SmokerSacred/tonight/releases/latest/download/Tonight.apk)** (Android 7 or newer)

<p>
  <img src="pictures/tonight.png" width="32%" alt="Tonight screen: pick your energy level and get a game from your own list">
  <img src="pictures/look-out-for.png" width="32%" alt="Look out for screen: suggested games with a reason and a price">
  <img src="pictures/game.png" width="32%" alt="A game's page with its price and a buy or wait answer">
</p>

## The problem

It's 9pm and you have an hour. You scroll through your library, nothing feels right, and you end up on your phone. Then a sale starts, and you buy a game that joins the pile.

Store pages and deal sites answer "what's cheap?". They don't know that you're tired, that you never finish 80-hour games, or that you already own three games just like this one.

## What it does

- **Tonight.** Say how much energy you have: Low, Okay or Up for it. It picks one game from what you have installed, and one from your backlog that's worth installing.
- **Look out for.** A short list of games you don't own that fit your taste and are well liked, each with the reason it was picked, such as "Because you finished God of War".
- **Deals.** What's on sale in your store, with a plain **Buy**, **Wait** or **Skip**. Search for any game to ask about it.
- **Price history.** How a game's price has changed since we started keeping track on 30 December 2026.
- **Sale alerts.** Tap "Tell me when it is on sale" on any game to get a notification.
- **Your list, quickly.** Tap covers, search (typos and short names like "gta" are fine), or paste a whole list from a note or a trophy site.

Stores covered: US, India, UK, Ireland, Canada, Australia, South Africa, Turkey and UAE.

## How it decides

There is no AI model and no paid placement. It's a set of rules you can read in [`logic.dart`](app/lib/logic.dart).

**What to play tonight.** Each game gets an effort level from its tags: a Souls-like is demanding, a farming game is relaxed. You can change it for any game. It never picks one that needs more energy than you have. After that, games you're already playing and games close to your taste come up more often, with some luck so it isn't the same answer every night.

**Whether a game suits you.** Every game is described by its player tags, and rare tags count for more than common ones. A new game is compared with:
1. the overall pattern of the games you play, finished and loved
2. the three liked games closest to it
3. what players of those games also play
4. the games you dropped, which count against it

**Whether it's any good.** Ratings from PlayStation players, Steam players and critics are combined, and a score from only a few people counts for less.

**Buy, Wait or Skip.**

| Answer | When |
|---|---|
| **Buy** | It suits you, it's well rated, it's on sale, and it's within your budget |
| **Wait** | A good fit, but it's full price, over your budget, or was clearly cheaper before |
| **Skip** | You own it, it isn't your kind of game, or there are better ones for your money |
| **Not sure** | There aren't enough ratings to say |

## Why not just use a deals site?

If you want the lowest price across many stores, use one. [Deku Deals](https://www.dekudeals.com) covers Switch, PlayStation, Xbox and Steam, and has years of price history. Tonight doesn't try to beat that.

Tonight is for the question that comes before price: *do I need this, or should I play something I already have?* That's why it starts from your own games, and why "Wait" and "Skip" are normal answers.

## What it can't do yet

- PlayStation prices only, and no iPhone or web version
- It can't read your PlayStation library by itself. That would need your Sony login, which this app won't ask for
- About 1,000 of its 10,000 or so games have ratings so far, so you'll see "Not sure" on some. More are added over time
- Price history is short because it only just began

## Install it

You need a phone with Android 7 or newer. There is no iPhone version.

1. Open the download link above on your phone.
2. Open the file. Android will say your browser can't install apps yet. Tap **Settings**, turn on **Allow from this source**, then go back.
3. Tap **Install**. Play Protect may warn you because the app isn't from the Play Store. Only carry on if you trust whoever sent you this link. All the code is on this page if you want to look first.
4. Turn "Allow from this source" back off when you're done.

## Good to know

- Prices are collected a few times a day, so check the price in the PlayStation Store before you pay.
- There is no account and nothing is sent to me. Your list is kept on your phone, and Android may include it in your phone's own Google backup. When you add or search for a game, its name is looked up on the PlayStation Store or Steam.
- Before you uninstall or change phones, use **Copy backup** in the app to save your list.
- The app tells you when a new version is out, but doesn't install it by itself. Download it and install it over the old one. Your list is kept.
- Something wrong or missing? [Tell us here](https://github.com/SmokerSacred/tonight/issues) (needs a GitHub account), or message whoever sent you the link.

Tonight is a hobby project. It is not made or approved by Sony or PlayStation.

## For developers

A Flutter app with no server of its own.

```
PlayStation Store ─┐
Steam, SteamSpy   ─┼─> tonight-prices (GitHub Actions) ─> JSON files ─> the app ─> all scoring on your phone
Critics' scores   ─┘
```

- [tonight-prices](https://github.com/SmokerSacred/tonight-prices) collects prices and ratings, and commits them as plain JSON. The app downloads only the files that changed.
- Your list never leaves the phone, so the matching has to run there. It's in [`logic.dart`](app/lib/logic.dart), with no network or screen code mixed in.
- [`measure.dart`](app/tool/measure.dart) checks the suggestions: it hides games a player loved and sees how high they come back.

To run the tests, clone `tonight-prices` into `prices/` next to `app/`, then run `flutter test` in `app/`. To build it, add your own signing key in `app/android/key.properties`.

Ideas and criticism are welcome in [Issues](https://github.com/SmokerSacred/tonight/issues).
