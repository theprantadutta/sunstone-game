# Store listing — Sunstone: Maya Temple Runner

## Icons

- Use `store/icon-512.png` for the Play listing. It is a 512×512 RGBA PNG
  with the winged sun on the title sky. Leave the corners square.
- The Android presets use `assets/icon/icon_192.png` for legacy launchers
  and the two 432×432 layers `adaptive_foreground.png` and
  `adaptive_background.png` for adaptive icons.
- The App Store icon comes from the iOS preset in the exported build.
  Its 1024×1024 source is `assets/icon/icon.png`. The preset also includes
  `icon_dark.png` and `icon_tinted.png` from the same directory.
- Regenerate all icon files with `python tools/make_icon.py`. Run
  `python tools/make_splash.py` separately for the launch sun.

## Store artwork (2.0.0, December 2026)

Every Play listing language has its own set, built by
`python tools/make_store_art.py [locale ...]` from `store/raw/<locale>/`:

- `screenshots/<locale>/phone/01–08.jpg` (1080×2160)
- `screenshots/<locale>/tablet/01–08.jpg` (1080×1920, 9:16). Upload the same
  set to **both** the 7-inch and the 10-inch tablet slots.
- `screenshots/<locale>/feature.png` (1024×500 feature graphic)

The locales match Play's listing codes: en-US (default), hi-IN, bn-BD, ar,
pt-BR, id, es-419, tr-TR, ru-RU, de-DE, it-IT, vi. The captions are in
`store/captions.json`: a headline and a small line for each shot, plus the
feature graphic's tagline. House and menu names follow `i18n/strings.csv`.
The generator lays out the text in headless Chrome, because Pillow cannot
shape Devanagari, Bengali or Arabic without libraqm. Set `CHROME` if the
browser isn't in the usual place.

Store order: 04_pack, 03_flare, 02_leap, 05_fire, 06_dawn, 01_title, 07_shop,
08_glyphs (`_order` in captions.json).

**Capturing the raw shots**: `tools/capture_store_shots.sh <serial> store/raw/<locale>/<phone|tablet> [lang]`
does the steps below. It uses a debug build in store-shots mode, one
language at a time, on the A24 (phone) and the Tab A9 (tablet):
`run-as com.pranta.sunstone touch files/dev_shots`, then
`echo <lang> > files/dev_lang` (the game's code: hi, pt, es, ...; nothing for
English). Launch the game and grab a `screencap` each time logcat prints
`[shot] <name>`, until `[shot] done`. Remove both flags afterwards. Shots mode
uses the year-round look (events off) and leaves the save untouched. en-US raws
are PNG and the other locales are JPEG (q90), which keeps the repo small.

**On Play since 2026-12-17:** the 2.0.0 icon, plus all 12 languages'
screenshots and feature graphics (asset names `v2-<locale>-...` in Play's
asset library). Play Console's upload control takes one file at a time and
orders assets by when they finish uploading, so upload each slot's files
one by one, in order.

**Release notes** for each version: `store/release-notes/<version>.txt`, in
Play's `<lang>...</lang>` format.

The App Store sets in `appstore/` still show the old design. See `IOS.md`.

## App details

- **App name** (30 max): `Sunstone: Maya Temple Runner` (was "Sunstone: Dusk Run"
  until Nov 2026; the new one carries the words people search for: Maya,
  temple, runner. The launcher label stays "Sunstone".)
- **Package**: `com.pranta.sunstone`
- **Category**: Game → Arcade
- **Tags**: Runner, Arcade, Casual, Offline (playable offline)
- **Contact email**: prantadutta1997@gmail.com
- **Website**: https://pranta.dev
- **Privacy policy URL**: *(host `legal/privacy.md` — e.g. https://pranta.dev/sunstone/privacy)*

## Short description (80 max)

Endless temple runner! Run, jump, slide and escape the jaguars in a Maya jungle.

(Until Dec 31, 2026: "Temple runner in the Maya underworld. Swipe, leap, slide and outrun the jaguars!";
changed, with the full descriptions, to the words people search for: endless,
run, jump, escape, jungle, adventure, offline. Never name other games here.
Until Nov 24, 2026: "Endless runner in a Maya temple. ..."; changed to lead with the searched words "temple runner".)

## Full description (4000 max)

Run, jump and slide through a dark Maya temple with a pack of jaguars right behind you! Sunstone is an endless runner game: a fast arcade adventure through the jungle and ancient temples. Play offline, no internet needed.

Every night, the sun goes down into Xibalba, the Maya underworld, and tonight you carry it. Your Sunstone is the only light on the road: it shows you the way, and it keeps the jaguars back. How far can you escape?

SWIPE, JUMP, SLIDE
Three lanes and sudden death. Swipe left and right round fallen stelae, swipe up to jump over low walls and pits, swipe down to slide under stone lintels and diving bats. Hit something head-on and the night is over.

TAP TO FLARE
Tap and the Sunstone flares, throwing its light far down the road so you can see what's coming. Jaguars caught in the light freeze to stone. But every flare costs light, and when your light runs out, the jaguar pack behind you catches up.

A WORLD PAINTED BY YOUR LIGHT
Sunstone looks like a Maya codex come to life. Inside your light, everything is painted in cinnabar, ochre and Maya blue. Outside it, the underworld is bare ink on night paper, and further out the dark swallows even that.

THE HOUSES OF XIBALBA
Each night is three Houses from the Popol Vuh, each with its own rules and its own look:
- House of Jaguars: stone guardians that only move in the dark
- House of Bats: they hunt bright light, so flare too much and they dive at you
- House of Gloom: even your embers barely glow
- House of Knives: obsidian blades in the road
- House of Cold: your light drains faster
- House of Fire: braziers, lava, and what waits between them

MAKE IT TO DAWN
Survive the three Houses and the sun rises. Then the next night begins, faster and harder, with new Houses. How many dawns can you reach?

SUN-DROPS AND SUN-STRINGS
Sun-drops feed your light, so keep collecting them. Take a whole line for a Sun-string bonus, and dodge at the very last moment for close calls that pay extra.

MORE TO PLAY FOR
- Daily dusk: the same road for everyone, once a day, named for its day in the Maya calendar
- Ranks: race players everywhere on the daily dusk, the week and all time
- Twenty-four glyphs to earn, each drawn like a scribe's sign
- Offerings: a gift for every day you come back
- Records of your deepest night, longest run and more

YOUR RUNNER, YOUR WAY
Choose your runner, then dress them in outfits and hats, and pick the colour of your Sunstone's light. Try everything on in a live 3D preview before you buy. Charms make your light last longer, and power-ups can save a run: an Ember shield relights your stone, a Jaguar ward turns a pouncing jaguar to stone, and a Head start has the sun carry you over the first 300 m.

SEASONS IN THE UNDERWORLD
Special nights arrive with the seasons, with new scenery, new looks and new surprises.

MADE FOR ONE THUMB
An easy running game to pick up, hard to master. Play in short bursts or chase one more dawn. Your progress is saved to your account, so sign in with Google to keep it on any phone.

Sunstone is free to play. It contains ads and optional in-app purchases: remove ads with a one-time purchase, or open everything with the Sunstone Pass (monthly or yearly, with a free trial).

Run, jump, escape. Make it to dawn.

## Content rating (IARC questionnaire)

- Category: **Game**
- Violence: **cartoon/fantasy, non-realistic** — the runner stumbles or falls; stone jaguars "catch" him (no blood, no gore, no injury shown). Answer *No* to realistic violence, blood, gore.
- Fear: mild (chased in the dark) — no horror imagery.
- Sexuality, language, drugs, alcohol, tobacco, gambling: **No**.
- User interaction: **Yes** — players choose a display name shown on public leaderboards (no chat, no user-generated content beyond the name).
- Shares location: **No**. Digital purchases: **Yes**.
- Expected rating: Everyone / PEGI 3–7.

## Target audience

**13 and over** (not designed for children; the game shows ads). Answer "No" to
"Could the app appeal to children?" only if the store listing/art stays as is.

## Data safety form

Overview: collects data **Yes**; all of it encrypted in transit **Yes** (HTTPS: the
API once hosted on https, Firebase, AdMob, Play); accounts: guest by default,
optional **username/password (email)** and **OAuth (Google)** sign-in; users can
delete their account **in the app** (Settings → Account → Delete account) and
**on the web** (the deletion URL below); partial deletion on request **No**.

"Shared" follows Play's meaning: service providers working for us (Firebase, the
server host) are not sharing. Data the AdMob SDK sends to Google for ads is.
Nothing is processed ephemerally only.

| Category → type | Shared | Required? | Purposes |
|---|---|---|---|
| Personal info → Name (runner name, auto-made, changeable) | No | Required | App functionality, Account management |
| Personal info → Email address (Google / email sign-in) | No | Optional | App functionality, Account management |
| Personal info → User IDs (Firebase uid, player id) | No | Required | App functionality, Analytics, Fraud prevention/security, Account management |
| Financial info → Purchase history (product, order id, receipt) | No | Optional | App functionality, Fraud prevention/security |
| Location → Approximate location (from IP, by AdMob) | Yes | Required | Advertising or marketing, Analytics, Fraud prevention/security |
| App activity → App interactions (our gameplay events; AdMob ad interactions) | Yes | Required | Analytics, Advertising or marketing, Fraud prevention/security |
| App activity → Other actions (runs, scores, cloud save) | No | Required | App functionality, Fraud prevention/security |
| App info and performance → Diagnostics (by AdMob) | Yes | Required | Analytics, Fraud prevention/security |
| Device or other IDs (advertising ID, app set ID; by AdMob; and the FCM notification token, with the phone's time zone, if notifications are allowed) | Yes | Required | Advertising or marketing, Analytics, Fraud prevention/security, App functionality |

Not collected: phone, address, other personal info, payment info (Play handles
it), precise location, messages, photos/videos, audio, files, calendar,
contacts, health, web browsing, installed apps, search history, crash logs.

- Account deletion URL (Play requires a web link): host a page explaining
  Settings → Account → Delete account, or email prantadutta1997@gmail.com.

## App access (Play Console → App content → App access)

Everything can be played without an account, but give reviewers both test
accounts so they can check sign-in and the paid perks. Choose "All or some
functionality is restricted" and add two sets of instructions:

The password is in the private `sunstone-api/CLAUDE.md` (this repo is public).

```
Free account
Username: test.user@sunstone.pranta.dev
Password: <from sunstone-api/CLAUDE.md>
Settings (top right) → Account → Use email → enter the email and password → Sign in.
```

```
Premium account (owns "Patron of the temple": no ads between runs, the Obsidian hue, 2,500 sun-drops)
Username: test.user.premium@sunstone.pranta.dev
Password: <from sunstone-api/CLAUDE.md>
Settings (top right) → Account → Use email → enter the email and password → Sign in.
To switch accounts: Settings → Account → Sign out, then sign in with the other one.
```

Re-create or reset them any time with `dotnet run manage-test-users.cs` in
`sunstone-api` (they need the hosted API to work in release builds).

## Ads

- "Contains ads": **Yes**.
- AdMob app + units: *(user creates; IDs go in the gitignored config, see CLAUDE.md)*.

## In-app products (Play Console → Monetize with Play → Products)

Must match `sunstone-api/src/Sunstone.Api/Purchases/Products.cs` and
`scripts/shop.gd` / `scripts/store.gd` exactly. All created and active in Play
Console (Oct 31, 2026). One-time products each have one purchase option `buy`
(Buy, backwards compatible), 174 countries, priced from USD. Play Billing
Library 9.1.0 (billing plugin 3.3.0).

| Product ID | Name | Description | Suggested price | Type in game |
|---|---|---|---|---|
| `sunstone_remove_ads` | Remove ads | No ads between runs. Offers you choose stay. | US$2.99 | non-consumable |
| `sunstone_patron` | Patron of the temple | No ads, 2,500 sun-drops and the Obsidian hue. | US$4.99 | non-consumable |
| `sunstone_drops_small` | A pouch of sun-drops | 1,000 sun-drops. | US$0.99 | consumable |
| `sunstone_drops_medium` | A jar of sun-drops | 5,500 sun-drops. | US$3.99 | consumable |
| `sunstone_drops_large` | A chest of sun-drops | 12,000 sun-drops. | US$7.99 | consumable |
| `sunstone_char_nina` | Nina | A runner of her own. | US$1.99 | non-consumable (look) |
| `sunstone_outfit_serpent` | Feathered serpent outfit | Outfit. | US$1.99 | non-consumable (look) |
| `sunstone_hat_crown` | Quetzal crown | Hat. | US$1.99 | non-consumable (look) |

### Subscription: `sunstone_pass` — Sunstone Pass

Benefits: every runner, outfit, hat and stone hue; all charms at full
strength; no ads between runs; Second wind without sun-drops. The server
grants the `pass` entitlement while Play says it runs (verify, RTDN
subscription notifications, a refresh when it lapses); refunds end it.

| Base plan | Price | Grace period | Offer (new customers, never had this subscription) |
|---|---|---|---|
| `monthly` (auto-renewing) | US$2.99 | 7 days | `trial-3d`: 3 days free |
| `yearly` (auto-renewing) | US$21.99 (~39% off 12 × monthly) | 14 days | `trial-7d`: 7 days free |

## Release checklist

1. Host the API at `https://sunstone.pranta.dev` (release builds talk to it).
2. Host `legal/privacy.md`, `legal/terms.md`, `legal/refund.md` and the account-deletion
   page; paste the URLs above.
3. Create the app in Play Console (package `com.pranta.sunstone`), upload
   `build/sunstone.aab` (`--export-release "Android Play"`) to **closed testing**.
4. After the first upload: copy the **app signing key SHA-1** from Play Console →
   Setup → App signing into Firebase (Android app) so Google sign-in works in
   Play-installed builds. Also add the upload key SHA-1:
   `61:D9:FE:78:02:71:C8:1E:9C:4E:3A:1B:12:0C:A1:A0:2C:6D:32:96`.
5. Replace `sunstone-api/google-play-service-account.json` (currently a copy of the
   Firebase admin key) with a real Play service account, invited in Play Console
   with "View financial data" — then purchases verify.
6. Create the in-app products above (the store is always open; no server switch).
7. AdMob: app + rewarded + interstitial units → config; `GAME_ADS_ENABLED=true`.
8. Closed test (12 testers × 14 days if your account needs it) → production.
