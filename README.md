# Lviv Power for Omarchy

![Lviv Power showing two days of planned outages for all 12 groups](preview.png)

Click the lightbulb in the Omarchy bar to fetch Lvivoblenergo’s hourly outage
schedule for all 12 groups. The panel shows today and tomorrow when published.
Times are for Kyiv. The schedule describes planned outages. It does not measure
power at any address. The widget fetches on demand and keeps the last successful
result in memory if a refresh fails.

Red blocks mark planned outages. The blue line shows the current Kyiv time.
Hover over a row for exact intervals. Stripes indicate missing information.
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
`curl`, and GNU `timeout`. Installation uses Omarchy's plugin manager and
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
python3 fetch.py
```

## Data source and privacy

Opening the popup makes an HTTPS request to the public Lvivoblenergo schedule
feed. It sends no address or account information and needs no API key. The
widget makes no background requests, and fetched schedules are held in
memory for the current shell session.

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
