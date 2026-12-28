# Quicker Reminders

A Mac app that sorts your Apple Reminders inbox on one screen.

> **Work in progress.** Version 0.1.

<!-- Screenshot of the sample reminders goes here -->

Reminders is quick to add to and slow to sort, because every date, priority and list is its own set of clicks. Quicker Reminders shows a whole list at once. You go down it, fix what needs fixing, and apply everything together.

## What it does

- **Keep or remove** each reminder. Removed ones move to a list called "Removed by Quicker Reminders" and are never deleted.
- **Effort** as `!`, `!!` or `!!!`, saved as the priority in Reminders.
- **Due date and list** from menus, or from the keyboard.
- **Suggestions** from Apple's on-device model. Dates are read from the reminder's title by a rule, not guessed.
- **Learns from you.** When you change a suggestion, it is remembered for next time.
- **Undo** for the last batch, even after you quit.
- **Flags**, if you turn them on in Settings.

Nothing changes in Reminders until you choose Apply.

## Keys

| Key | Does |
| --- | --- |
| ↑ ↓ | Move between reminders |
| X | Keep or remove |
| 0 1 2 3 | Effort |
| T, M, N | Due today, tomorrow, no date |
| ⌘ Return | Apply |

## Privacy

There is no account, no server and no tracking. Suggestions are made on your Mac. Your corrections and the last undo are stored in `~/Library/Application Support/Quicker Reminders`.

## Build it

Needs macOS 14 or later and Xcode 26 or later. Suggestions need macOS 26 with Apple Intelligence. Without it, you can still sort by hand.

```sh
./build.sh samples   # opens with made-up reminders
./build.sh run       # opens with your own
```

The app ends up in the `build` folder. macOS may ask for access to Reminders again after each build, because the app is not signed with a developer account.

## How it's organized

- `Sources/TriageCore`: sorting rules, prompts and sample data. `./build.sh test` checks these.
- `Sources/QuickerReminders`: the app, and the code that talks to Reminders.

## Credits

Designed by Daksh Rana and built with Claude. Not affiliated with Apple.
