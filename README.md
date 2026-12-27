<p align="center"><img src="docs/hero.jpg" alt="The same page at 09:00, bright and white, and at 23:00, dim and warm; between them, the list of times, each with its brightness and color temperature" width="900"></p>

# Super Daylight

Your monitor's brightness and color temperature, by the hour. You keep a list of times (06:00, 09:00,
18:00…), each with its own brightness and warmth, and when a time comes the screen changes by itself.
It works with external monitors, and needs no location and no sunset.

**Status: v0.5.2.** A list of up to 24 times, a live preview while you edit, a pause with its own
values and shortcut, optional notices, and a bar icon.

## See it

> A screen recording captures neither the monitor's brightness nor its tint. In these recordings both
> were added afterwards, from the values the plugin had on the screen at each moment, so the real
> effect depends on your monitor. They, and the pictures below, show the factory list of 0.5.0; the current
> values are under [Settings](#settings).

**The time comes, the screen changes.** Each time has its own brightness and temperature. When it
arrives they are applied, with a notice if you want one.

![The list of times with 06:00 marked as now; seconds later a new time arrives, the screen turns dimmer and warmer, the mark moves to it and a notice shows its values](docs/demo/auto.gif)

**See any time before it comes.** Press **View** on a time to put it on the screen right away, without
changing anything. **Back** returns to the values in force now.

![View on 09:00 turns the screen bright and white, on 18:00 a little softer, on 23:00 dim and warm; Back returns to the current time](docs/demo/view.gif)

**Edit it with your eyes.** While you move the brightness and the temperature, the screen shows them.
Save or cancel, and it goes back to the current time.

![Editing 18:00: the brightness slider goes down to 28% and the temperature to 3500 K, with the screen following, and the time is saved](docs/demo/edit.gif)

**Pause it for a while.** One shortcut gives you a normal screen for 30 minutes, for a photo or a video
at night. Press it again, or let the time run out, and the schedule is back.

![A dim, warm screen turns bright with the shortcut, the pause row says when it ends, and the shortcut brings the dim screen back](docs/demo/pause.gif)

## What it does

<p align="center"><img src="docs/screenshots/list.png" alt="The settings window: the pause on top and ten times, each with a check, its brightness, its color temperature, and View and Edit buttons" width="640"></p>

- **A list of fixed times.** Each one has a check, a brightness (1–100%) and a color temperature
  (1000–6500 K, or **No tint**). The last checked time that has passed is the one in force; before the
  first one of the day, the last one of yesterday is.
- **Applied when you log in.** Turn the computer on at any hour and it starts with the values of that
  hour.
- **Your manual changes stay.** If you change the brightness with your keys, it is left alone until the
  next time comes.
- **It waits for the monitor.** If the screen is off when a time comes, the change is applied when it is
  back on. A monitor you plug in gets the current values.
- **A pause with its own values.** Duration, brightness, temperature and shortcut are yours to change. A
  time that comes during the pause waits for it to end, and the pause survives a shell restart.
- **Turning it off gives you a normal screen.** The brightness of the pause and no tint, once. After
  that the screen is left alone.
- **Optional notices.** One for each time that comes, and when a pause starts and ends. Off by default.
- **All by keyboard, or all by mouse.** The keys are at the bottom of the window.
- English and Spanish, following Omarchy's language.

**A bar icon.** Hover to see the current time and the next one, or the minutes left of a pause. Left
click opens the window; right click turns the schedule on and off. The icon dims while it is off.

<p align="center"><img src="docs/screenshots/bar.png" alt="The bar icon with its tooltip: now 06:00, 50%, 5000 K, next 09:00, 65%, no tint; and the same icon during a pause, with 30 minutes left" width="600"></p>

## What it touches

- **Brightness:** through Omarchy's own `omarchy-brightness-display`, which talks to external monitors
  over DDC/CI. The value is read back afterwards, and sent again if it did not stick.
- **Color temperature:** through `hyprsunset`, with `hyprctl hyprsunset`. If it is not running, it is
  started when a tint is needed.
- **One shortcut:** Super + Ctrl + Alt + P, added to the running Hyprland with `hyprctl eval`. If another
  binding already uses it, it is not added and a notice tells you.
- **Your Hyprland files are never written.** It only reads the profile times in `hyprsunset.conf`,
  because at those times hyprsunset sets its own temperature and the plugin has to send the right one
  again.
- **No root, no network.** The files it writes are listed under [Data](#data).

## Install

```bash
omarchy plugin add https://github.com/LeninZapata/omarchy-super-daylight.git --enable
```

The sun icon appears on the right of the bar and the factory times start working at once. Click the
icon to make them yours.

### Uninstall

Turn it off first (right click on the icon), so your screen goes back to normal, then:

```bash
omarchy plugin remove leninzapata.super-daylight
```

Your settings are kept, so a reinstall picks them up. To erase them:

```bash
rm -rf ~/.config/omarchy/super-daylight
```

### Requirements

- Omarchy with Hyprland's Lua config (tested on Omarchy 4.6 with Hyprland 0.57).
- `hyprsunset`, for the color temperature.
- For an external monitor, one that answers to DDC/CI (some have it as an option in their own menu).
  To check, this has to print a number:

  ```bash
  omarchy-brightness-display
  ```

## Settings

The factory list is made for a room with some light. **Factory values** in the window brings it back.

| Time | On | Brightness | Temperature |
|---|---|---|---|
| 00:00 | yes | 13% | 4300 K |
| 03:00 | no | 8% | 3700 K |
| 06:00 | yes | 40% | 5400 K |
| 09:00 | yes | 50% | no tint |
| 12:00 | no | 50% | no tint |
| 15:00 | no | 43% | no tint |
| 18:00 | yes | 36% | 5800 K |
| 21:00 | yes | 29% | 4900 K |
| 22:00 | yes | 21% | 4500 K |
| 23:00 | yes | 14% | 4300 K |

| Setting | Factory value | Range |
|---|---|---|
| Pause: duration | 30 min | 1–480 min |
| Pause: brightness | 43% | 1–100% |
| Pause: temperature | no tint | 1000–6500 K or no tint |
| Pause: shortcut | Super + Ctrl + Alt + P | Super, Ctrl or Alt, plus a key |
| Notify changes | off | on, off |

## Data

| Path | What |
|---|---|
| **`~/.config/omarchy/super-daylight/settings.json`** | your times and settings |
| `$XDG_RUNTIME_DIR/omarchy-super-daylight/state.json` | the last values applied and the end of the pause; gone when you shut down |

You can edit `settings.json` by hand: changes are read at once. If it has an error, nothing is applied
and the file is not overwritten; the window says what is wrong.

## Known limits

- **The same values for every monitor.** There is no list per monitor.
- **The change is direct,** not gradual.
- **Tested with one external monitor.** Laptop panels go through the same Omarchy command, but they have
  not been tested.
- The normal screen you get when you turn it off uses the pause's brightness: a monitor has no default
  brightness to go back to.
- Another program that sets the color temperature on its own schedule will get in the way.

## Scripting

```bash
omarchy-shell leninzapata.super-daylight state                       # JSON: current time, next, pause, …
omarchy-shell leninzapata.super-daylight setSlot 22:30 on 25 3400    # add or change a time
omarchy-shell leninzapata.super-daylight setSlot 09:00 on 50 none    # none = no tint
omarchy-shell leninzapata.super-daylight removeSlot 22:30
omarchy-shell leninzapata.super-daylight setEnabled off              # or on
omarchy-shell leninzapata.super-daylight startPause 45               # minutes; 0 = the ones in the settings
omarchy-shell leninzapata.super-daylight endPause
omarchy-shell leninzapata.super-daylight togglePause
omarchy-shell leninzapata.super-daylight setNotify on                # or off
omarchy-shell leninzapata.super-daylight openSettings
omarchy-shell leninzapata.super-daylight closeSettings
```

What it applied, and when: `journalctl --user -t super-daylight`.

## Changelog

What changed in each version is in [changelog.md](changelog.md).

## Development

```
├── manifest.json        # plugin manifest: a service and a bar widget
├── Service.qml          # decides what applies now, applies it, retries, pause, shortcut, IPC
├── Schedule.js          # pure: the time in force, the next one, what is left to apply
├── Settings.js          # pure: factory values, ranges, validation and edits of settings.json
├── Binds.js             # pure: the pause shortcut
├── BindsProbe.qml       # asks Hyprland which shortcuts are taken, with a few tries
├── BarWidget.qml        # the bar icon
├── SettingsWindow.qml   # the window: the list, the keyboard, the draft being edited
├── SlotEditor.qml       # the controls of one time, or of the pause
├── Check.qml            # a checkbox
├── bin/
│   ├── read-binds       # that question, limited in time and size
│   ├── set-brightness   # one value to one monitor, read back
│   └── set-temperature  # one temperature, or no tint, read back
├── i18n/                # en.json, es.json
└── tests/               # unit tests, the window tested offscreen, and live checks
```

- Unit tests: `node --test tests/*.test.mjs`
- The window, without showing it: `tests/offscreen.sh` (layout) and `tests/views.sh en /tmp/views` (a
  picture of every view)
- The shortcut query, against a fake Hyprland that hangs or never stops: `tests/shortcut-probe.sh`
- `tests/live-*.sh` change your screen for a few minutes and restore it. Do not type while they run.
- Validate the manifest: `omarchy plugin validate .`
- After editing QML or JS, reload the shell: `omarchy restart shell`

## License

[MIT](LICENSE).
