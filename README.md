# Garmin Instinct Crossover — Connect IQ apps

A small collection of Connect IQ apps for the **Garmin Instinct Crossover**
(1-bit 176×176 MIP display, round screen, physical analog hands). Built for a
low-power / emergency use case: everything is readable in sunlight with the
backlight off, and nothing needs a phone or internet.

All apps are designed for **direct sideload** — copying the `.prg` straight to
`GARMIN/Apps/` on the watch's USB mass-storage volume (this bypasses the small
store-install memory quota and runs fine).

## Apps

| Folder | App | What it does |
|---|---|---|
| `tallymeter/` | **TallyMeter** | Multi-counter / tally tool. |
| `clickcounter/` | **ClickCounter** | Simple single-tap counter. |
| `watchface-hnt-wf/` | **HNT-WF** | Watch face: big digital time, date, battery + days left, weather with icon and a severe-weather warning. Hands always track real time. |
| `checklist/` | **Checklist** | Offline checklist. Push a plain-text list from the PC, bar items off on the watch, and add/edit items on-device with an arcade-style character wheel. See `checklist/README.md`. |

## Prebuilt binaries

Signed `.prg` files for every app are attached to the latest
[release](../../releases). To install, mount the watch as a USB drive and copy
the `.prg` into `GARMIN/Apps/`, then safely eject.

## Building from source

Requires the [Connect IQ SDK](https://developer.garmin.com/connect-iq/sdk/) and
a developer key.

```bash
monkeyc -d instinctcrossover -f <app>/monkey.jungle -o <app>.prg \
  -y ~/.garmin/developer_key.der -r -O2
```

The device target id is `instinctcrossover`. These were built against SDK 9.3.1.

## Notes

- 1-bit display: only pure black/white is used.
- The round screen means text is kept inside an inscribed area, away from the
  curved edges.
- `checklist/` includes `hnt_check.py`, a terminal companion that bakes a
  plain-text list into the app and deploys it (Connect IQ apps can't read loose
  files from flash at runtime, so list items are compiled in; checked state and
  on-watch edits live in the app's Storage).

## License

MIT — see [LICENSE](LICENSE).
