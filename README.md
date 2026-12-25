# ADHOUSED

A chore app for homes with ADHD in them. It remembers what needs doing, shows one thing to start with, and never keeps score of what you didn't get to.

Native iOS app and widgets for iPhone, iOS 26.1 and later. Everything stays on your iPhone, unless you share your home with others through iCloud.

<p align="center">
  <img src="docs/screenshots/today.jpg" width="24%" alt="Today, with one chore up next and three more below it">
  <img src="docs/screenshots/timer.jpg" width="24%" alt="The focus timer, a disk that shrinks above the steps of a chore">
  <img src="docs/screenshots/rooms.jpg" width="24%" alt="The Home tab with a tile for every room">
  <img src="docs/screenshots/wins.jpg" width="24%" alt="The Wins tab with a chart of the week">
  <img src="docs/screenshots/live-activities.jpg" width="24%" alt="Live Activities for today and for a timer">
  <img src="docs/screenshots/widgets.jpg" width="24%" alt="Widgets for the Home Screen">
  <img src="docs/screenshots/today-quattro.jpg" width="24%" alt="Today in a dark terminal theme">
  <img src="docs/screenshots/timer-cyberpunk.jpg" width="24%" alt="The focus timer in the Cyberpunk theme">
</p>

## What it does

**Today.** One chore at a time, with a button to finish it and a button to just start for a few minutes. "Something else", "Not today" and "Help me choose" are always one tap away. If the day has too much in it, a short check-in keeps only what fits. Everything can be undone.

**Quick add.** Type "Vacuum the stairs every week 15 min" and press Return. The app works out the room, the icon, the rhythm and the length, and the field is ready for the next one. There's also a catalog of common chores, room by room.

**Focus timer.** A colored disk that shrinks, with the chore's small steps next to it. It keeps running above the tab bar, on the Lock Screen and in the Dynamic Island. When time is up it asks whether you're done, did some of it, or want five more minutes.

**Small steps.** When a chore is hard to begin, one tap breaks it into steps small enough to just start. That's Apple Intelligence on the iPhone itself, so nothing is sent anywhere. On iPhones without it, you write the steps yourself.

**Rooms.** Every chore has a ring that empties as it gets closer to being due, and every room shows how it's doing overall.

**Wins.** What got done this week and month, in charts and in plain numbers. No scores to lose.

**Reminders.** Each chore gets one of three styles:

| Style | What happens |
| --- | --- |
| Gentle | A notification now and then until it's done |
| Sticky | Stays on the Lock Screen until it's done |
| Alarm | Rings a real alarm at a time you pick if it still isn't done |

Reminders keep to your daytime hours, make way for a Focus, and stop during a break.

**Chores that fit real life.** The clock can start over each time a chore is done, follow set days, or wait for whenever you have time. After a trip or a rough patch, chores carry on without a pile waiting for you.

**Outside the app.**

- Live Activities on the Lock Screen and in the Dynamic Island for today, the timer and alarms
- Two widgets for the Home Screen, Lock Screen and StandBy, with checks to tap
- Four buttons for Control Center, the Lock Screen and the Action button
- Siri, Shortcuts and Spotlight: "Add a chore in ADHOUSED", "What's next in ADHOUSED"
- A Focus filter that decides which reminders may come through

**Sharing a home.** Everyone sees the same chores on their own iPhone, through iCloud. Chores can belong to one person, take turns, or go to whoever gets there first.

**Looks.** 21 themes from quiet linen to a terminal, each in light and dark, with your own colors, icon styles, app icons and larger type if you like.

**Accessibility.** VoiceOver, Voice Control, Switch Control, the largest text sizes, Reduce Motion, Increase Contrast and bold text are part of every screen. With every push, Apple's accessibility audit checks names and tap targets on 15 screens.

## How it's built

```text
App/                      The app
  Shell/                  Tabs, sheets, links, undo, notifications, Siri shortcuts
  State/                  What the screens show: AppSession and HouseholdSnapshot
  Features/               One folder per screen
  Components/             Rows and cards that several screens use
Widgets/                  Widgets, controls and Live Activities
UITests/                  Taps through the app, the Lock Screen and an accessibility audit
Packages/ADHOUSEDCore/    Everything the app and its widgets share
  Models/                 What's stored (SwiftData)
  Services/               Finishing, putting off, planning the day, insights
  Services/Sync/          Sharing a home through CloudKit
  Reminders/              Notifications, alarms and the Today Live Activity
  Focus/                  The timer
  Glance/                 What widgets and Live Activities show
  Intents/                Actions for Siri, widgets and controls
  DesignSystem/           Themes, type, icons and shared views
```

The core package also builds and tests on a Mac, without a simulator.

## Working on it

You need Xcode 27.2 or later. Signing is set up in `Config/Signing.xcconfig`.

```bash
swift test --package-path Packages/ADHOUSEDCore   # Unit tests
./scripts/deploy.sh device                        # Install on a connected iPhone
./scripts/deploy.sh testflight                    # Upload a build to TestFlight
```

Debug builds understand launch arguments that put the app in a known state. They replace the simulator's data with a demo home:

```text
--demo-household --theme-quattro --dark-mode --open-timer
--demo-household --theme-quiet --gallery-widgets
```

`App/State/DemoLaunch.swift` has the full list.

Every push builds the app on GitHub, runs all tests, taps through the app in a simulator, and takes a screenshot of every line in `scripts/ci/screenshot-scenarios.txt`. The pictures are attached to the run as "screenshots".

### Before a release

Version 2.0 stores two new kinds of records in iCloud, so finished chores reach the other iPhones in a shared home. Before the first TestFlight or App Store build, open the [CloudKit Console](https://icloud.developer.apple.com), choose the container `iCloud.com.oxramos.adhoused`, and deploy the schema changes to production. Until then chores still sync, but their history doesn't.
