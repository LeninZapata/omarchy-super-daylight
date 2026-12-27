# Changelog

## 0.5.2 - 2026-12-26
- [fix] Reading Hyprland's shortcuts now has a time limit (5 s), a size limit (1 MB) and 5 tries at most, each one later than the last. Before, a hung Hyprland stalled it and bad answers were retried forever.
- [new] A notice when the pause shortcut could not be set because Hyprland did not answer. Opening the settings, saving them or reloading Hyprland tries again.

## 0.5.1 - 2026-12-26
- [update] New factory values: 50% from 09:00, 14% at 23:00, and less warmth in the evening. The pause is now 43%. Your own list is not changed.

## 0.5.0 - 2026-12-26
- [new] README with recordings, license and preview image.
- [update] Brighter factory values, for a room with some light: 65% by day, 20% at 23:00. Your own list is not changed.
- [update] Clearer Spanish texts.

## 0.4.1 - 2026-12-26
- [fix] Editing one of the last times left its controls hidden below the list; now the list scrolls so the whole editor is in view.
- [update] New factory values: softer nights (10% at 23:00, 9% at 00:00) and slightly brighter days. Your own list is not changed.

## 0.4.0 - 2026-12-25
- [new] Optional notices (off by default): one on each time that comes, and when a pause starts and ends.
- [update] Turning Super Daylight off now brings back a normal screen: the pause brightness and no tint. After that it leaves the screen alone.

## 0.3.0 - 2026-12-25
- [new] Pause: use other values for a while (30 minutes by default), then the screen goes to the time in force at that moment.
- [new] Shortcut to start and end the pause, SUPER + CTRL + ALT + P by default; it is never placed over another one.
- [new] The pause has its own row in the window (duration, brightness, temperature and shortcut), and the bar icon shows the minutes left.

## 0.2.1 - 2026-12-25
- [new] View button on each time (key `v`): shows that brightness and temperature right away, without editing; press Back or Esc to return.

## 0.2.0 - 2026-12-25
- [new] Bar icon: click to open the list of times, right-click to turn the schedule on or off; hover to see the current and next time.
- [new] Settings window: turn each time on or off, add, move, edit and remove times, or go back to the factory list, by mouse or keyboard.
- [new] While you edit a time, the screen shows its brightness and temperature; closing the editor brings back what applies now.
- [new] English and Spanish.

## 0.1.0 - 2026-12-25
- [new] A list of times, each with its own switch, brightness and color temperature, applied when its time comes.
- [new] The current slot is applied when you log in; changes you make by hand stay until the next slot.
- [new] Console commands: `state`, `setSlot`, `removeSlot` and `setEnabled`.
