import unittest
from datetime import date

from fetch import GROUPS, parse_schedule


class ScheduleTest(unittest.TestCase):
    def test_midnight_before_menu_rotation(self):
        def item(key, day):
            return {"name": key, "rawHtml": f"<p>Графік погодинних відключень на {day}</p>"}
        payload = [{"menuItems": [item("Today", "20.12.2026"), item("Tomorrow", "21.12.2026"),
                                  item("Arhiv", "22.12.2026")]}]
        result = parse_schedule(payload, date(2026, 12, 21))
        self.assertEqual([d["date"] for d in result["days"]], ["2026-12-21"])

    def test_current_schedule_excludes_archive_and_markup(self):
        schedule = """
          <p>Графік погодинних відключень на 28.11.2026</p>
          <p>Інформація станом на 21:22 27.11.2026</p>
          <p>Група 1.1. Електроенергії немає з 11:00 до 14:30 та з 22:00 до 24:00.</p>
          <p>Група 1.2. Електроенергія є.</p>
          <p>Група 2.1. &lt;img src="https://example.invalid/tracker"&gt;</p>
        """
        payload = {"hydra:member": [{"menuItems": [
            {"name": "Today", "rawHtml": schedule},
            {"name": "Arhiv", "rawHtml": schedule},
            {"name": "Tomorrow", "rawHtml": schedule},
        ]}]}
        result = parse_schedule(payload, date(2026, 11, 28))
        self.assertEqual(len(result["days"]), 1)
        day = result["days"][0]
        self.assertEqual(day["published"], "21:22 27.11.2026")
        self.assertEqual([row["group"] for row in day["rows"]], GROUPS)
        self.assertEqual([row["status"] for row in day["rows"][:4]],
                         ["11:00–14:30, 22:00–24:00", "clear", "unknown", "unknown"])


if __name__ == "__main__":
    unittest.main()
