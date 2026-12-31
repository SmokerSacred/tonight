# Tonight

An Android app for PlayStation players. It helps you pick what to play tonight, and tells you whether a game on the PlayStation Store is worth buying now or later.

**[Download Tonight for Android](https://github.com/SmokerSacred/tonight/releases/latest/download/Tonight.apk)**

It's free, with no ads and no account. It never asks for your PlayStation password.

<p>
  <img src="pictures/tonight.png" width="32%" alt="Tonight screen: pick your energy level and get a game from your own list">
  <img src="pictures/look-out-for.png" width="32%" alt="Look out for screen: suggested games with a reason and a price">
  <img src="pictures/game.png" width="32%" alt="A game's page with its price and a buy or wait answer">
</p>

## Install it

You need a phone with Android 7 or newer. There is no iPhone version.

1. Open the download link above on your phone.
2. Open the file. Android will say your browser can't install apps yet. Tap **Settings**, turn on **Allow from this source**, then go back.
3. Tap **Install**. Play Protect may warn you because the app isn't from the Play Store. Only carry on if you trust whoever sent you this link. All the code is on this page if you want to look first.
4. Turn "Allow from this source" back off when you're done.

## Start here

1. Four quick screens ask for your store, what you're playing, what's in your backlog and which games you loved. Skip any you like, but pick at least one game. The more you add, the better the suggestions.
2. **Tonight**: say how much energy you have and it picks something from your own games.
3. **Look out for**: games you don't have that fit your taste, and are well liked by other players or critics.
4. **Deals**: what's on sale in your store, with a plain Buy, Wait or Skip.
5. Open any game and tap **Tell me when it is on sale** to get a notification when it goes on sale.

Stores covered: US, India, UK, Ireland, Canada, Australia, South Africa, Turkey and UAE.

## Good to know

- Prices are collected once a day, so check the price in the PlayStation Store before you pay.
- There is no account and nothing is sent to me. Your list is kept on your phone, and Android may include it in your phone's own Google backup. When you add or search for a game, its name is looked up on the PlayStation Store or Steam.
- Before you uninstall or change phones, use **Copy backup** in the app to save your list.
- The app doesn't update itself. To update, download it again from the same link and install it over the old one. Your list is kept.
- Something wrong or missing? [Tell us here](https://github.com/SmokerSacred/tonight/issues) (needs a GitHub account), or message whoever sent you the link.

Tonight is a hobby project. It is not made or approved by Sony or PlayStation.

## For developers

It's a Flutter app, in `app/`. The daily price list comes from [tonight-prices](https://github.com/SmokerSacred/tonight-prices). For the tests, clone that repo into `prices/` next to `app/`. For a build, add your own signing key in `app/android/key.properties`.
