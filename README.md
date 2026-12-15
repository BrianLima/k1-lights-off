# K1 lights off

Turns a Creality K1's chamber light off when the printer has been idle for a
while. The default is 10 minutes.

- **Idle** means no print running or paused, and both heater targets at 0
- The light comes back on as soon as a print is started, at the brightness it
  had
- Tapping the printer's screen, or its copy in Fluidd, turns the light back on
  and restarts the timer. This needs
  [k1-screen-mirror](https://github.com/BrianLima/k1-screen-mirror)
- If you turned the light off yourself, it stays off

## Requirements

- A rooted K1 or K1C with Klipper and Moonraker, such as from the
  [Creality Helper Script](https://github.com/Guilouz/Creality-Helper-Script)
- An `[output_pin LED]` section, which the stock config has
- `[save_variables]` to remember a changed timeout after a restart. The Helper
  Script adds it

Tested on a K1 and a K1C with firmware 1.3.5.22. The K1 Max and K1 SE have the
same `[output_pin LED]` in Creality's config, so it will probably work there
too, but that has not been tested.

## Install

Run these from your computer, in this folder:

```sh
ssh root@<printer-ip> "mkdir -p /usr/data/k1-lights-off"
scp -O led_idle.cfg install.sh uninstall.sh root@<printer-ip>:/usr/data/k1-lights-off/
ssh root@<printer-ip> "sh /usr/data/k1-lights-off/install.sh"
```

The installer stops if the printer isn't idle or has unsaved config changes. It
restarts Klipper, and restores the old config if Klipper doesn't start.

## Use

Send these from the Fluidd console:

| Command | Effect |
|---|---|
| `LED_IDLE_TIMEOUT` | Shows the timeout and the current state |
| `LED_IDLE_TIMEOUT MINUTES=15` | Sets and saves the timeout |
| `LED_IDLE_TIMEOUT MINUTES=0` | Turns the feature off |

## Limitations

- It adds a `SDCARD_PRINT_FILE` macro that turns the light on and then starts
  the print. Klipper won't start if another macro with that name exists

- The printer's screen still shows the bulb as on after the timer turns the
  light off. To turn it back on, tap anywhere except the bulb button
- The timer checks every 15 seconds, so it may miss the light being switched off
  and on faster than that

## Uninstall

```sh
ssh root@<printer-ip> "sh /usr/data/k1-lights-off/uninstall.sh"
```

This removes the include from `printer.cfg`, `led_idle.cfg` and its backups, the
saved timeout, and the `/usr/data/k1-lights-off` folder. Your other config
changes are kept. It has the same checks as the installer, and puts everything
back if Klipper doesn't start.

Earlier versions left a `printer.cfg.bak-<date>` file. The uninstaller lists
these instead of deleting them, because other tools use the same kind of name.

If you deleted the folder, copy it to the printer again first.

## License

GPL-3.0, see [LICENSE](LICENSE).
