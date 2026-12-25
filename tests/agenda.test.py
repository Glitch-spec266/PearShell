import datetime as dt
import importlib.util
import os
import time
from pathlib import Path

os.environ["TZ"] = "America/Chicago"
time.tzset()
spec = importlib.util.spec_from_file_location("agenda", Path(__file__).parent.parent / "PearShell/assets/agenda.py")
agenda = importlib.util.module_from_spec(spec)
spec.loader.exec_module(agenda)

ICS = """BEGIN:VCALENDAR
VERSION:2.0
PRODID:test
BEGIN:VEVENT
UID:class
SUMMARY:Class
DTSTART;TZID=America/Chicago:20260901T190000
DTEND;TZID=America/Chicago:20260901T220000
RRULE:FREQ=WEEKLY;BYDAY=TU,TH;UNTIL=20270201T000000Z
EXDATE;TZID=America/Chicago:20261224T190000
END:VEVENT
BEGIN:VEVENT
UID:class
SUMMARY:Class moved
RECURRENCE-ID;TZID=America/Chicago:20261222T190000
DTSTART;TZID=America/Chicago:20261223T080000
DTEND;TZID=America/Chicago:20261223T090000
END:VEVENT
BEGIN:VEVENT
UID:trip
SUMMARY:Trip
DTSTART;VALUE=DATE:20261221
DTEND;VALUE=DATE:20261224
END:VEVENT
BEGIN:VEVENT
UID:birthday
SUMMARY:Birthday
DTSTART;VALUE=DATE:20001226
RRULE:FREQ=YEARLY
END:VEVENT
BEGIN:VEVENT
UID:utc
SUMMARY:Call
DTSTART:20261226T030000Z
DTEND:20261226T040000Z
END:VEVENT
BEGIN:VEVENT
UID:flood
SUMMARY:Flood
DTSTART:19700101T000000Z
RRULE:FREQ=HOURLY;BYMINUTE=0,1,2,3,4,5,6,7,8,9;BYSECOND=0,1,2,3,4,5,6,7,8,9
END:VEVENT
BEGIN:VEVENT
UID:never
SUMMARY:Never
DTSTART:20000101T000000Z
RRULE:FREQ=SECONDLY;BYMONTH=2;BYMONTHDAY=31
END:VEVENT
BEGIN:VEVENT
UID:off
SUMMARY:Cancelled
STATUS:CANCELLED
DTSTART:20261223T150000Z
END:VEVENT
END:VCALENDAR
"""
got = {d["date"]: [e["title"] for e in d["events"]] for d in agenda.agenda(ICS, dt.date(2026, 12, 22))}
assert got == {
    "2026-12-22": ["Trip"],
    "2026-12-23": ["Trip", "Class moved"],
    "2026-12-25": ["Call"],
    "2026-12-26": ["Birthday"],
}, got
later = agenda.agenda(ICS, dt.date(2026, 12, 29))
assert later[0]["date"] == "2026-12-29" and later[0]["events"][0]["start"].startswith("2026-12-29T19:00"), later
print("ok")
