# Lviv Power for Omarchy

Click the lightbulb in the Omarchy bar to fetch Lvivoblenergo’s hourly outage
schedule for all 12 groups. The panel shows today and tomorrow when published.
Times are for Kyiv. The schedule describes planned outages. It does not measure
power at any address. The widget fetches on demand and keeps the last successful
result in memory if a refresh fails.

## Install locally

Requires Omarchy Shell, Python 3, system timezone data, `curl`, and GNU `timeout`.
From this checkout:

```sh
install -d ~/.config/omarchy/plugins/levan.lviv-power/i18n
install -m 644 manifest.json BarWidget.qml fetch.py ~/.config/omarchy/plugins/levan.lviv-power/
install -m 644 i18n/*.json ~/.config/omarchy/plugins/levan.lviv-power/i18n/
omarchy plugin enable levan.lviv-power --section centerEnd --index 0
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

[Official outage site](https://poweron.loe.lviv.ua/)
