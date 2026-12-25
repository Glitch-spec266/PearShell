#!/usr/bin/env python3
"""Print the coming week of a private iCal address as JSON.

The address is read from the file given as the first argument, never from the command
line, because anyone who has it can read the calendar. The last download is kept, so the
list still works without a network.
"""
import datetime as dt
import json
import os
import signal
import sys
import urllib.request

from dateutil.rrule import rrulestr
from icalendar import Calendar

DAYS = 7


class TooSlow(Exception):
    """An invitation from anyone can carry a repeat rule that takes hours to expand."""


def too_slow(*_):
    raise TooSlow


signal.signal(signal.SIGALRM, too_slow)


def as_local(value):
    """A date stays a date, a time becomes local time."""
    if isinstance(value, dt.datetime):
        return value.astimezone()
    return value


def event_length(event):
    start = event["DTSTART"].dt
    if event.get("DTEND"):
        return event["DTEND"].dt - start
    if event.get("DURATION"):
        return event["DURATION"].dt
    return dt.timedelta(0) if isinstance(start, dt.datetime) else dt.timedelta(days=1)


def listed(event, name):
    value = event.get(name)
    for part in value if isinstance(value, list) else [value] if value else []:
        for item in part.dts:
            yield item.dt


def key(value):
    if isinstance(value, dt.datetime):
        return value.astimezone(dt.timezone.utc)
    return value


def starts(event, first, last):
    """Start times of a repeating event that can touch the days first..last."""
    start = event["DTSTART"].dt
    whole_day = not isinstance(start, dt.datetime)
    base = dt.datetime.combine(start, dt.time()) if whole_day else start
    text = event["RRULE"].to_ical().decode()
    if whole_day:
        text = ";".join(p[:14] if p.startswith("UNTIL=") else p for p in text.split(";"))
    elif base.tzinfo is None:
        text = text.replace("Z", "")
    begin = dt.datetime.combine(first, dt.time()) - event_length(event) - dt.timedelta(days=1)
    end = dt.datetime.combine(last, dt.time()) + dt.timedelta(days=2)
    if base.tzinfo is not None:
        begin, end = begin.replace(tzinfo=base.tzinfo), end.replace(tzinfo=base.tzinfo)
    for found in rrulestr(text, dtstart=base):
        if found > end:
            break
        if found >= begin:
            yield found.date() if whole_day else found


def agenda(data, today):
    last = today + dt.timedelta(days=DAYS - 1)
    events = [e for e in Calendar.from_ical(data).walk("VEVENT") if e.get("DTSTART")]
    moved = {(str(e.get("UID")), key(e["RECURRENCE-ID"].dt)) for e in events if e.get("RECURRENCE-ID")}
    days = {}
    for event in events:
        if str(event.get("STATUS", "")).upper() == "CANCELLED":
            continue
        uid, length = str(event.get("UID")), event_length(event)
        if event.get("RRULE") and not event.get("RECURRENCE-ID"):
            skip = {key(d) for d in listed(event, "EXDATE")}
            signal.setitimer(signal.ITIMER_REAL, 1)
            try:
                found = [s for s in starts(event, today, last) if key(s) not in skip and (uid, key(s)) not in moved]
            except TooSlow:
                continue
            finally:
                signal.setitimer(signal.ITIMER_REAL, 0)
        else:
            found = [event["DTSTART"].dt]
        for start in found:
            start, end = as_local(start), as_local(start + length)
            whole_day = not isinstance(start, dt.datetime)
            first_day = start if whole_day else start.date()
            last_day = end - dt.timedelta(days=1) if whole_day else (end - dt.timedelta(microseconds=1)).date()
            day = max(first_day, today)
            while day <= min(max(last_day, first_day), last):
                days.setdefault(day, []).append({
                    "title": str(event.get("SUMMARY", "Busy")),
                    "allDay": whole_day,
                    "start": "" if whole_day else start.isoformat(),
                    "end": "" if whole_day else end.isoformat(),
                })
                day += dt.timedelta(days=1)
    return [{"date": d.isoformat(), "events": sorted(days[d], key=lambda e: (not e["allDay"], e["start"]))} for d in sorted(days)]


def main():
    source = sys.argv[1]
    cache = os.path.join(os.environ.get("XDG_CACHE_HOME") or os.path.expanduser("~/.cache"), "pearshell-calendar.ics")
    try:
        with open(source) as f:
            url = f.read().strip()
    except FileNotFoundError:
        url = ""
    if not url.startswith("https://"):
        print(json.dumps({"connected": False, "days": []}))
        return
    try:
        with urllib.request.urlopen(url, timeout=20) as reply:
            data = reply.read(20_000_000)
        Calendar.from_ical(data)
        with open(os.open(cache + ".tmp", os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600), "wb") as f:
            f.write(data)
        os.replace(cache + ".tmp", cache)
    except (OSError, ValueError):  # offline or a broken answer: use the last good one
        try:
            with open(cache, "rb") as f:
                data = f.read()
        except FileNotFoundError:
            print(json.dumps({"connected": True, "offline": True, "days": []}))
            return
    print(json.dumps({"connected": True, "days": agenda(data, dt.date.today())}))


if __name__ == "__main__":
    main()
