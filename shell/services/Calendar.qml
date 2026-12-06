pragma Singleton

import QtQuick
import Quickshell

// Calendar events from the daemon (grimshell/src/calendar.rs): every .ics in
// calendar.dir. Keeps one window of events loaded: the month on screen (±1
// week) plus the next `calendar.upcoming_days` days, and refreshes when the
// files change (also when edited elsewhere) or the day rolls over.
// Lua: calendar = { dir = nil, week_start = 1, upcoming_days = 30 }
Singleton {
    id: root

    readonly property var cfg: Config.data.calendar ?? ({})
    readonly property int weekStart: cfg.week_start ?? 1 // 0 = Sunday, 1 = Monday
    readonly property int upcomingDays: cfg.upcoming_days ?? 30
    // day and month names follow clock.locale (default: the system locale)
    readonly property var locale: Config.clock.locale ? Qt.locale(Config.clock.locale) : Qt.locale()
    function fmt(d: date, f: string): string {
        return d.toLocaleDateString(locale, f);
    }

    // first day of the month being looked at (set by the calendar page)
    property date view: new Date(today.getFullYear(), today.getMonth(), 1)
    property date today: dayOf(new Date())
    property var events: [] // { uid, title, start: Date, end: Date, all_day, recurring, editable, location, description }
    property bool loaded: false
    property int requestId: 0

    function dayOf(d: date): date {
        return new Date(d.getFullYear(), d.getMonth(), d.getDate());
    }
    function addDays(d: date, n: int): date {
        return new Date(d.getFullYear(), d.getMonth(), d.getDate() + n);
    }
    function iso(d: date): string {
        const p = n => String(n).padStart(2, "0");
        return `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())}`;
    }
    function isoTime(d: date): string {
        const p = n => String(n).padStart(2, "0");
        return `${iso(d)}T${p(d.getHours())}:${p(d.getMinutes())}`;
    }
    // "2026-12-06" or "2026-12-06T16:30:00" -> local Date
    function parse(s: string): date {
        const m = s.match(/^(\d+)-(\d+)-(\d+)(?:T(\d+):(\d+)(?::(\d+))?)?/);
        return m ? new Date(+m[1], +m[2] - 1, +m[3], +(m[4] ?? 0), +(m[5] ?? 0), +(m[6] ?? 0)) : new Date(NaN);
    }

    function refresh() {
        const viewStart = addDays(view, -7);
        const viewEnd = addDays(new Date(view.getFullYear(), view.getMonth() + 1, 1), 7);
        const from = viewStart < today ? viewStart : today;
        const upTo = addDays(today, upcomingDays + 1);
        const to = viewEnd > upTo ? viewEnd : upTo;
        requestId++;
        Config.send({ type: "calendar", id: requestId, from: iso(from), to: iso(to) });
    }
    onViewChanged: refresh()
    onTodayChanged: refresh()
    Component.onCompleted: refresh()

    Connections {
        target: Config
        function onCalendarResults(msg) {
            if (msg.id !== root.requestId)
                return;
            root.events = (msg.events ?? []).map(e => Object.assign({}, e, {
                    start: root.parse(e.start),
                    end: root.parse(e.end)
                }));
            root.loaded = true;
        }
        function onCalendarChanged() {
            root.refresh();
        }
        function onReadyChanged() {
            root.refresh();
        }
    }

    // events touching a local day
    function on(day: date): var {
        const d0 = dayOf(day), d1 = addDays(d0, 1);
        return events.filter(e => e.start < d1 && (e.end > d0 || (+e.end === +e.start && e.start >= d0)));
    }
    // from now (or a day) onwards, for the "Upcoming" list
    function upcoming(limit: int): var {
        const now = new Date();
        const until = addDays(today, upcomingDays + 1);
        return events.filter(e => (e.all_day ? e.end > today : e.end > now || e.start >= now) && e.start < until).slice(0, limit);
    }

    // "Today · 16:30 – 17:15", "Sat 12 Dec · all day"
    function when(e): string {
        const p = n => String(n).padStart(2, "0");
        const hm = d => `${p(d.getHours())}:${p(d.getMinutes())}`;
        const dayName = d => {
            const diff = Math.round((dayOf(d) - today) / 86400000);
            if (diff === 0)
                return "Today";
            if (diff === 1)
                return "Tomorrow";
            return fmt(d, diff > 0 && diff < 7 ? "dddd" : "ddd d MMM");
        };
        if (e.all_day) {
            const last = addDays(e.end, -1);
            return +last > +e.start ? `${dayName(e.start)} – ${dayName(last)} · all day` : `${dayName(e.start)} · all day`;
        }
        if (+e.end === +e.start)
            return `${dayName(e.start)} · ${hm(e.start)}`;
        const sameDay = +dayOf(e.end) === +dayOf(e.start) || (+e.end === +dayOf(e.end) && +addDays(dayOf(e.end), -1) === +dayOf(e.start));
        return sameDay ? `${dayName(e.start)} · ${hm(e.start)} – ${hm(e.end)}` : `${dayName(e.start)} ${hm(e.start)} – ${dayName(e.end)} ${hm(e.end)}`;
    }

    // ev: { uid?, title, start: Date, end: Date, all_day, location, repeat }
    function save(ev) {
        Config.send({
            type: "calendar_save",
            uid: ev.uid ?? "",
            title: ev.title,
            start: ev.all_day ? iso(ev.start) : isoTime(ev.start),
            end: ev.all_day ? iso(ev.end) : isoTime(ev.end),
            all_day: ev.all_day,
            location: ev.location ?? "",
            repeat: ev.repeat ?? "none"
        });
    }
    function remove(uid: string) {
        Config.send({ type: "calendar_delete", uid: uid });
    }

    // day rollover
    Timer {
        interval: 30000
        running: true
        repeat: true
        onTriggered: {
            const t = root.dayOf(new Date());
            if (+t !== +root.today)
                root.today = t;
        }
    }
}
