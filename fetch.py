import json
import re
import subprocess
from datetime import date, datetime, timedelta
from html.parser import HTMLParser
from zoneinfo import ZoneInfo

URL = "https://api.loe.lviv.ua/api/menus?page=1&type=photo-grafic"
MAX_BYTES = 16 * 1024 * 1024
GROUPS = [f"{group}.{subgroup}" for group in range(1, 7) for subgroup in (1, 2)]
TIME = r"(?:[01][0-9]|2[0-3]):[0-5][0-9]"
DATE = r"[0-9]{2}\.[0-9]{2}\.[0-9]{4}"


class ScheduleText(HTMLParser):
    def __init__(self, html):
        super().__init__()
        self.parts = []
        self.feed(html)
        self.close()

    def handle_starttag(self, tag, attrs):
        if tag in ("p", "br", "div"):
            self.parts.append("\n")

    def handle_endtag(self, tag):
        if tag in ("p", "div"):
            self.parts.append("\n")

    def handle_data(self, data):
        self.parts.append(data)


def parse_day(html, expected_date):
    if not isinstance(html, str) or not 0 < len(html) <= 24000:
        return None
    lines = [" ".join(line.split()) for line in "".join(ScheduleText(html).parts).splitlines()]
    heading = next((line for line in lines if line.startswith("Графік погодинних відключень")), "")
    day = re.search(DATE, heading)
    if not day or day[0] != expected_date.strftime("%d.%m.%Y"):
        return None
    published = next((re.search(rf"{TIME} {DATE}", line) for line in lines
                      if line.startswith("Інформація станом на")), None)
    rows = {}
    for line in lines:
        row = re.fullmatch(r"Група ([1-6]\.[12])\.\s*(.*)", line)
        if not row:
            continue
        group, status = row.groups()
        windows = re.findall(rf"\bз ({TIME}) до ({TIME}|24:00)\b", status)
        if status.rstrip(".") == "Електроенергія є":
            rows[group] = "clear"
        elif windows and status.startswith("Електроенергії немає") and len(windows) <= 12:
            rows[group] = ", ".join(f"{start}–{end}" for start, end in windows)
        else:
            rows[group] = "unknown"
    return {
        "date": expected_date.isoformat(),
        "published": published[0] if published else "",
        "rows": [{"group": group, "status": rows.get(group, "unknown")} for group in GROUPS],
    }


def parse_schedule(payload, today: date):
    menus = payload if isinstance(payload, list) else payload["hydra:member"]
    items = menus[0]["menuItems"]
    if not isinstance(items, list) or len(items) > 32:
        raise ValueError("Unexpected schedule menu")
    current = {item["name"]: item for item in items if item["name"] in ("Today", "Tomorrow")}
    days = []
    for offset, name in enumerate(("Today", "Tomorrow")):
        expected = today + timedelta(days=offset)
        # Around midnight the provider may not have rotated the menu labels yet.
        for key in (name, "Tomorrow" if name == "Today" else "Today"):
            item = current.get(key, {})
            day = parse_day(item.get("rawHtml"), expected) or parse_day(item.get("rawMobileHtml"), expected)
            if day:
                days.append(day)
                break
    return {"today": today.isoformat(), "days": days}


def main():
    payload = subprocess.run(
        ["curl", "-q", "--fail", "--silent", "--show-error", "--proto", "=https",
         "--max-time", "10", "--max-filesize", str(MAX_BYTES), URL],
        check=True, capture_output=True, timeout=12,
    ).stdout
    today = datetime.now(ZoneInfo("Europe/Kyiv")).date()
    print(json.dumps(parse_schedule(json.loads(payload), today)))


if __name__ == "__main__":
    try:
        main()
    except (subprocess.SubprocessError, OSError, ValueError, KeyError, TypeError, IndexError):
        raise SystemExit("Could not read the Lvivoblenergo schedule")
