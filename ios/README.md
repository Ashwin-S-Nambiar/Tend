# tend for ios

how the app is built and released. the [main readme](../README.md) covers what it does.

## how it's put together

- **one data file.** `Core/Store` holds everything in one json file in the app group, so the app, its widgets and its shortcuts read the same thing. field names match the android app, so backups move between the two.
- **pure logic.** schedules, reminders, actions, history and undo in `Core/` are ports of the android code, with their own tests.
- **56 notifications.** `Core/Notifier` lines up the next 56 reminders after every change, under the system's limit of 64. if they ever run out, the last one asks you to open tend.
- **system controls.** tabs, sheets, menus, swipe actions, pickers and glass are swiftui's. no packages.
- **reduced motion.** movement becomes fades, and haptics and sound go quiet.

```
ios/
  App/       today, dose sheet, medicines, editor, history, you, welcome, pip
  Core/      data, schedules, reminders, notifications, shared with the widgets
  Widgets/   home-screen and lock-screen widgets
  Tests/     logic tests
  Config/    plists and entitlements
```

## running it

needs xcode 26 or later. open `Tend.xcodeproj`, pick your team under signing for both targets, and run. the bundle id and app group are mine, so change `in.co.ashwin.tend` to your own to run it on a phone.

```sh
xcodebuild test -project ios/Tend.xcodeproj -scheme Tend -destination 'platform=iOS Simulator,name=iPhone 18 Pro'
```

debug builds take `tend://debug/sample` (sample medicines and a week of logs), `tend://debug/night` (the same with today logged) and `tend://debug/welcome` (a clean start).

## releasing

a `v*` tag builds the android app on github. the ipa is built on a mac, because github's own macs can keep a build waiting until it gives up. push the tag, then run `npm run release:ios`: it builds a clean copy of the tag for the version in `package.json`, checks the file and attaches it to the release. `npm run release:ios -- 1.2.0` does it for another version. it needs xcode and a signed in `gh`. there's no apple certificate in the repo or its secrets; whoever installs it signs it.

without a mac, `gh workflow run ios-release.yml -f tag=v1.2.0` builds the same thing on github.

`sh ios/ipa.sh` builds the same file into `ios/build/`.
