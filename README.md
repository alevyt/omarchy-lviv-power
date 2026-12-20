# Lviv Power for Omarchy

![Lviv Power showing two days of planned outages for all 12 groups](preview.png)

Click the lightbulb in the Omarchy bar to fetch Lvivoblenergo’s hourly outage
schedule for all 12 groups. The panel shows today and tomorrow when published.
Times are for Kyiv. The schedule describes planned outages. It does not measure
power at any address.

## Countdown and reminders

Select your group by clicking its row or using the group picker. The bar shows
hours and minutes until the next planned outage. It turns amber in the final
15 minutes, then red while counting down to the scheduled end. A blue dot
means tomorrow’s schedule is available. A question mark means the schedule
could not be confirmed. On vertical bars, hover for countdown details.

The widget checks the public schedule at startup, every 15 minutes and at
Kyiv midnight. Opening the panel also refreshes data older than a minute.
A desktop reminder is sent once per scheduled start and group during the
last 15 minutes before an outage. This history resets when the shell restarts.
Reminders pause after a failed refresh until the next successful check.

Choose **My group** to see just your row and **All groups** to return.
Adjacent outage periods across midnight count as one event.

Red blocks mark planned outages. The blue line shows the current Kyiv time.
Hover over an outage for its exact times and duration. Stripes indicate missing information.
Tomorrow’s schedule continues to the right of today’s when available. Use the refresh
button to check for updates.

Choose your outage group above the schedule to highlight its row on every
published day. The widget saves your choice locally. Open the group picker
again to choose another group or clear the selection.

If you don’t know your group, open the picker and select **Find my group by
address**. Search for your settlement and street, then enter your building
number and confirm a result to save that group.

## Install

Requires Omarchy Shell with bar widget support, Python 3, system timezone data,
`curl`, `notify-send` (libnotify), and GNU coreutils. Installation uses Omarchy's plugin manager and
requires no administrator privileges.

```sh
omarchy plugin add https://github.com/alevyt/omarchy-lviv-power --enable
```

The widget starts to the right of the clock. If you already installed an
earlier local copy, the plugin manager will report a duplicate ID. If you have
local edits to keep, back up that copy before removing it and installing from
GitHub.

## Disable or remove

Hide the widget while keeping its installed files:

```sh
omarchy plugin disable levan.lviv-power
```

To uninstall it, review the removal prompt:

```sh
omarchy plugin remove levan.lviv-power
```

## Move the widget

| Position | Command |
| --- | --- |
| Left | `omarchy bar move levan.lviv-power --section left` |
| Center | `omarchy bar move levan.lviv-power --section center` |
| Right | `omarchy bar move levan.lviv-power --section right` |
| Left of the centered clock | `omarchy bar move levan.lviv-power --section centerBegin` |
| Right of the centered clock | `omarchy bar move levan.lviv-power --section centerEnd --index 0` |

## Verify

```sh
omarchy plugin validate .
python3 -B -m unittest
node --test test_timeline.mjs  # Node.js is only needed for this test
python3 fetch.py
```

## Data source and privacy

Background and manual refreshes request the public Lvivoblenergo schedule
over HTTPS. They send no address, group or account information. The last
successful response stays in memory for the current shell session. Desktop
notifications include the selected group and outage times.

Address searches send the entered search terms and selected address identifiers
to Lvivoblenergo’s address directory when you select **Search** or press Enter.
The widget passes lookup data to Python over standard input. Python contacts
the directory directly over HTTPS without following redirects or putting
address details in command-line arguments. The widget saves only the chosen group locally.

[Official outage site](https://poweron.loe.lviv.ua/) ·
[Public schedule feed](https://api.loe.lviv.ua/api/menus?page=1&type=photo-grafic)

## License

The plugin code is available under the [MIT License](LICENSE).
Lvivoblenergo provides the outage schedules.
