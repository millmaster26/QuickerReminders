<p align="center"><img src="docs/icon.png" width="128" alt="Quicker Reminders app icon"></p>

<h1 align="center">Quicker Reminders</h1>

<p align="center">A Mac app that sorts your Apple Reminders inbox on one screen.</p>

<p align="center"><b>Work in progress · Download coming soon</b></p>

<p align="center"><img src="docs/screenshot-sorting.png" alt="A list of sample reminders, each with effort, due date and list controls, and two marked for removal"></p>

<table>
  <tr>
    <th align="center" width="50%">Set a date in one click</th>
    <th align="center" width="50%">Or pick any day</th>
  </tr>
  <tr>
    <td><img src="docs/screenshot-date-menu.png" alt="The due date menu, with Today, Tomorrow, Next Monday, Choose a Date and No Date"></td>
    <td><img src="docs/screenshot-calendar.png" alt="A calendar open above a reminder's due date"></td>
  </tr>
</table>

<p align="center"><sub>Shown with the sample reminders that come with the app.</sub></p>

## Why Quicker Reminders

Reminders is quick to add to and slow to sort, because every date, priority and list is its own set of clicks. Quicker Reminders shows a whole list at once. You go down it, fix what needs fixing, and apply everything together.

## Features

### Sort

- ✅ **Keep or remove**: removed reminders move to a list called "Removed by Quicker Reminders" and are never deleted
- ❗ **Effort**: `!`, `!!` or `!!!`, saved as the priority in Reminders
- 📅 **Due date and list**: from menus, a calendar or the keyboard
- 🚩 **Flags**: if you turn them on in Settings

### Suggestions

- ✨ **On your Mac**: Apple's on-device model suggests effort and a list
- 🗓️ **Dates by rule**: read from the reminder's title, not guessed
- 🧠 **Learns from you**: when you change a suggestion, it is remembered for next time

### Safe to Try

- 🔒 **Nothing changes until you choose Apply**
- ↩️ **Undo**: for the last batch, even after you quit

## Keyboard

| Key | Does |
| --- | --- |
| ↑ ↓ | Move between reminders |
| X | Keep or remove |
| 0 1 2 3 | Effort |
| T, M, N | Due today, tomorrow, no date |
| ⌘ Return | Apply |

## Privacy

There is no account, no server and no tracking. Suggestions are made on your Mac. Your corrections and the last undo are stored in `~/Library/Application Support/Quicker Reminders`.

## Requirements

- macOS 14 or later
- macOS 26 with Apple Intelligence for suggestions. Without it, you can still sort by hand.

## Installation

### Download

Coming soon.

### Build from Source

Needs Xcode 26 or later.

```sh
./build.sh samples   # opens with made-up reminders
./build.sh run       # opens with your own
```

The app ends up in the `build` folder. macOS may ask for access to Reminders again after each build, because the app is not signed with a developer account.

## How It's Organized

- `Sources/TriageCore`: sorting rules, prompts and sample data. `./build.sh test` checks these.
- `Sources/QuickerReminders`: the app, and the code that talks to Reminders.

## Credits

Designed by Daksh Rana and built with Claude. Not affiliated with Apple.
