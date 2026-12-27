<p align="center">
  <a href="https://tend.ashwin.co.in">
    <img src="./docs/screenshots/ipad-today.webp" width="100%" alt="Tend on an iPad: Apidra due at dinner with Take, Snooze and Skip, the rest of the day in two columns, and a side column with this week, running low and the current course">
  </a>
</p>

<p align="center">
  <a href="https://tend.ashwin.co.in"><strong>tend.ashwin.co.in</strong></a>
  &nbsp;·&nbsp;
  <a href="https://github.com/Ashwin-S-Nambiar/Tend/releases/latest">download</a>
  &nbsp;·&nbsp;
  <a href="#installing-it">installing it</a>
  &nbsp;·&nbsp;
  <a href="#what-it-does">what it does</a>
  &nbsp;·&nbsp;
  <a href="#running-it">running it</a>
</p>

<br>

tend is a gentle medicine reminder for iphone, ipad and android. add what you take and when, and pip, a small teal capsule, taps you on the shoulder at each time. the phone keeps its own reminders, Taken and Snooze work from the notification, and nothing leaves the device: no account, no server.

this repo holds the ios app in [`ios/`](./ios/README.md), the android app in [`android/`](./android/README.md) and their page at the root, served at [tend.ashwin.co.in](https://tend.ashwin.co.in). the screenshots use sample medicines; they show the app, not a treatment plan.

## what it does

<p align="center">
  <img src="./docs/screenshots/iphone-today.webp" width="30%" alt="Today on iPhone: Time for Apidra, 14 units before food, with Take, then the rest of the day">
  &nbsp;
  <img src="./docs/screenshots/android-late.webp" width="30%" alt="A late lunch dose on Android: Time for Apidra, 35 minutes ago, with Take and Took it at 1:15 PM">
  &nbsp;
  <img src="./docs/screenshots/iphone-night.webp" width="30%" alt="After the last dose on iPhone: a navy sky with a moon, Pip asleep and All done for today, 9 of 9 logged">
</p>

- **a short start.** the first run asks for a name if you want to be greeted by it, your usual wake, meal and sleep times, and permission to remind you.
- **times around your day.** link a medicine to waking, a meal or bedtime, or give it a clock time. move breakfast and everything tied to it moves too. weekends can have their own times.
- **different doses at different times,** like 14, 8 and 6 units of insulin across meals. tend records the plan; it never calculates doses.
- **on the minute,** with a follow-up 30 minutes later if nothing is logged.
- **log from the notification.** Taken, Snooze 10 min and Skip work without opening the app. with names hidden, it just says "Time for your 8:00 AM medicines".
- **late is fine.** log a late dose for now or for when it was due. missed ones wait at the top of today until you say what happened, and history shows how late each one was. everything has Undo.
- **history without streaks.** look at a week, a month, three months or any two dates, filter by medicine, open a day, change an entry, and share the lot as a file.
- **every kind of medicine.** tablets, capsules, liquids, insulin, injections, inhalers, drops, creams and patches each get their own fields.
- **flexible schedules.** every day, some weekdays, every few days, on-and-off cycles, once, or when needed with gaps and limits. courses end on their own.
- **shorthand and label scanning.** `Metformin 500mg 1-0-1 PC` fills the form, or the camera reads the label on the device.
- **refills.** each dose takes from the count, and tend warns when about a week is left.
- **widgets, shortcuts, travel and backup.** home-screen widgets, long-press shortcuts, siri on iphone, home time or local time when you travel, a medicines card, a calendar export and a json backup that moves between the two apps.

<p align="center">
  <img src="./docs/screenshots/iphone-medicines.webp" width="23%" alt="Medicines on iPhone: Metformin with 6 left and refill soon, Apidra, Lantus, Amoxicillin on day 3 of 5, Vitamin D3 and Paracetamol">
  &nbsp;
  <img src="./docs/screenshots/android-schedule.webp" width="23%" alt="The schedule step on Android: meal times, a reminder 15 minutes before meals and 14 units at breakfast">
  &nbsp;
  <img src="./docs/screenshots/android-history.webp" width="23%" alt="History on Android: a ring for each of the last seven days, 44 taken and 4 skipped, and the entries for today">
  &nbsp;
  <img src="./docs/screenshots/android-dark.webp" width="23%" alt="Today on Android in the dark theme: navy surfaces with the teal Take button">
</p>

on tablets, today opens into two columns and lists sit beside their details, in portrait and landscape.

<p align="center">
  <img src="./docs/screenshots/ipad-medicines.webp" width="48%" alt="Medicines on iPad: the list beside Apidra with its three doses, refill status and the last two weeks">
  &nbsp;
  <img src="./docs/screenshots/tab-today.webp" width="48%" alt="Today on an Android tablet: a rail on the left, the dose due now, and a side column with the week and refills">
</p>

## installing it

tend isn't on the app store or the play store. each release has a file for both.

- **android 8 and up.** open the apk and allow your browser to install apps once. updates install over the top.
- **iphone and ipad on ios 26.1 and up.** the ipa isn't signed, so sign it with your own apple account through [sidestore](https://sidestore.io), [altstore](https://altstore.io) or xcode, then turn on developer mode and trust it in settings. a free account works, but the app has to be refreshed every 7 days; a paid developer account stretches that to a year.

## how reminders work

both apps turn schedules into the same list of reminders and follow-ups with the same pure code, once in kotlin (`core/Reminders.kt`) and once in swift (`Core/Reminders.swift`). they differ in how the phone is told.

- **android** arms one alarm at a time, for the earliest reminder. when it rings, `Alarms.ring` posts everything due and arms the next. alarms survive reboots, clock and zone changes and updates.
- **ios** has no such alarm, so `Notifier` hands the system the next 56 reminders. it allows 64 waiting at once, and the rest are kept for refills and a nudge to open tend if the list ever runs out.

any change to the data lines them up again and clears notifications for doses already logged, so a dose taken in the app never rings later. the notification buttons run the same actions as the screens.

## the design

the object is pip's day: sunrise, noon, dusk and night, each with its own wash, orb and hill. teal is the one action colour.

- **pip.** a capsule whose eyes run on hand-written springs: gaze, blink, poke and a few moods. both apps and the page run the same rig.
- **type.** gabarito for headings and buttons, rethink sans for reading. a dose sits beside its medicine's name in a lighter weight, and long lines wrap, so an amount is never cut off.
- **glass.** bars, buttons and menus are liquid glass over pip's sky: the system's own on ios, and [backdrop](https://github.com/Kyant0/AndroidLiquidGlass) on android.
- **sheets.** the system's on ios. on android, one component with 1:1 drag, rubber-banding, flick to close and predictive back, narrower on tablets.
- **juggling the day.** at launch pip balances the sunrise, noon, dusk and night on its head, then tosses them. on a first run they land on the setup track. after that each one flies to its own row in today, while pip hops onto the card.
- **sound and touch.** every sound is synthesized, paired with a named haptic, and silenced by reduced motion.
- **night.** after the last bedtime dose, today turns navy with a sleeping pip, and the bars go navy with it in either theme.
- **the page.** one day, scrolled from a 7:45 am dose to pip asleep at 10:35 pm, with real screenshots in css device frames for either phone. nothing shifts as it loads.

## the stack

| layer   | choices                                                                                                                    |
| ------- | -------------------------------------------------------------------------------------------------------------------------- |
| ios     | swift, swiftui with liquid glass, widgetkit, app intents, vision text recognition; no packages                             |
| android | kotlin 2.4, jetpack compose, backdrop, kotlinx.serialization, ml kit text recognition; no navigation or material libraries |
| page    | static html, css and two small typescript modules, built with vite 8                                                       |
| tooling | biome, playwright for the share image, github actions for the apk and ipa                                                  |
| hosting | vercel for the page, github releases for the apps                                                                          |

## running it

the ios app needs xcode 26 or later, the android app jdk 17 and platform 37. see [`ios/README.md`](./ios/README.md) and [`android/README.md`](./android/README.md) for building and releasing.

the page needs node 24:

```sh
npm install
npm run dev          # http://localhost:5173
npm run check        # lint and format
npm run build
```

`node scripts/og.mjs` renders the share image.

## the shape of it

```text
ios/            the iphone and ipad app
android/        the android app
index.html      the page
src/            the day scroller, download links, pip's eye rig and the page's css
public/         fonts, icons, app screenshots, share image and 404 page
docs/           readme screenshots and the android design notes
scripts/        share image rendering
```

## known rough edges

- **not in the stores.** updates are a newer download, and on ios a free account means a refresh every 7 days.
- **focus on ios** can hold reminders back unless tend is on its allowed list.
- **battery savers on android.** autostart screens move between os versions; tend falls back to battery settings, then the app's own page.
- **label scanning** reads latin script only and works best on flat labels.
- **accessibility** still needs a voiceover, talkback and largest-font pass on a real phone.

<details>
<summary><strong>the page</strong></summary>

<br>

![The marketing page on desktop: Your medicines, on time, with Pip leaning on the full stop, buttons for iPhone and Android, and two phones showing Today on a sunrise-yellow sky](./docs/screenshots/site-desktop.webp)

<p align="center">
  <img src="./docs/screenshots/site-phone.webp" width="32%" alt="The marketing page on a phone: the headline, buttons for iPhone and Android, and the Today screen below">
</p>

</details>

## references

the medicine fields draw on NHS guidance for [insulin](https://www.nhs.uk/medicines/insulin/rapid-acting-insulin/how-and-when-to-take-rapid-acting-insulin/), [topical treatments](https://www.nhs.uk/medicines/mometasone-for-skin/how-and-when-to-use-mometasone-for-skin/), [patches](https://www.nhs.uk/medicines/buprenorphine-for-pain/how-and-when-to-use-buprenorphine/), [inhalers](https://www.nhs.uk/medicines/salbutamol-inhaler/how-and-when-to-use-salbutamol-inhalers/) and [drops](https://www.nhs.uk/medicines/dexamethasone-eye-drops/how-and-when-to-use-dexamethasone-eye-drops/). tend records a prescribed plan; it does not give treatment advice.
