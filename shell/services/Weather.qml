pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Weather from Open-Meteo (open-meteo.com: free, no account or API key).
// Where: weather.location = "Santo Domingo" (looked up with Open-Meteo's
// geocoding, in your language), or { lat = 18.47, lon = -69.9, name = "Home" },
// or nil: guessed from your IP address (ipapi.co), city level.
// Lua: weather = { location, units = "metric" | "imperial", interval = 30 }
// IPC: grimshell ipc weather refresh | get
Singleton {
    id: root

    readonly property var cfg: Config.data.weather ?? ({})
    readonly property bool enabled: cfg.enabled !== false
    readonly property bool imperial: cfg.units === "imperial"
    readonly property string unit: imperial ? "°F" : "°C"
    readonly property string windUnit: imperial ? "mph" : "km/h"
    readonly property string lang: (Qt.locale().name || "en").split("_")[0]

    // where (resolved)
    property real lat: NaN
    property real lon: NaN
    property string place: ""

    // now
    property bool ready: false
    property string error: ""
    property real temp: 0
    property real feels: 0
    property int humidity: 0
    property real wind: 0
    property int code: 0
    property bool isDay: true
    readonly property string text: describe(code).text
    readonly property string icon: iconFor(code, isDay)
    // [{ date, code, max, min, rain }] — today first
    property var days: []
    readonly property real high: days[0]?.max ?? temp
    readonly property real low: days[0]?.min ?? temp
    property date updated

    function deg(v: real): string {
        return `${Math.round(v)}°`;
    }

    // WMO weather codes (open-meteo.com/en/docs)
    function describe(c: int): var {
        if (c === 0)
            return { text: "Clear", icon: "clear" };
        if (c === 1)
            return { text: "Mostly clear", icon: "partly" };
        if (c === 2)
            return { text: "Partly cloudy", icon: "partly" };
        if (c === 3)
            return { text: "Overcast", icon: "cloud" };
        if (c === 45 || c === 48)
            return { text: "Fog", icon: "foggy" };
        if (c >= 51 && c <= 57)
            return { text: "Drizzle", icon: "rainy_light" };
        if (c >= 61 && c <= 67)
            return { text: c >= 65 ? "Heavy rain" : "Rain", icon: c >= 65 ? "rainy_heavy" : "rainy" };
        if (c >= 71 && c <= 77)
            return { text: "Snow", icon: "weather_snowy" };
        if (c >= 80 && c <= 82)
            return { text: "Showers", icon: "rainy" };
        if (c === 85 || c === 86)
            return { text: "Snow showers", icon: "weather_snowy" };
        if (c >= 95)
            return { text: "Thunderstorm", icon: "thunderstorm" };
        return { text: "—", icon: "cloud" };
    }
    // Material Symbols name
    function iconFor(c: int, day: bool): string {
        const k = describe(c).icon;
        if (k === "clear")
            return day ? "clear_day" : "clear_night";
        if (k === "partly")
            return day ? "partly_cloudy_day" : "partly_cloudy_night";
        return k;
    }

    function get(url: string, done) {
        const x = new XMLHttpRequest();
        x.onreadystatechange = () => {
            if (x.readyState !== XMLHttpRequest.DONE)
                return;
            if (x.status !== 200) {
                root.error = `${url.split("/")[2]}: ${x.status || "offline"}`;
                return;
            }
            try {
                done(JSON.parse(x.responseText));
            } catch (e) {
                root.error = String(e);
            }
        };
        x.open("GET", url);
        x.send();
    }

    function refresh() {
        if (!enabled)
            return;
        const loc = cfg.location;
        if (loc && typeof loc === "object" && loc.lat !== undefined) {
            locate(loc.lat, loc.lon, loc.name ?? "");
        } else if (typeof loc === "string" && loc.trim() !== "") {
            get(`https://geocoding-api.open-meteo.com/v1/search?count=1&language=${lang}&name=${encodeURIComponent(loc.trim())}`, r => {
                const hit = r.results?.[0];
                if (!hit) {
                    root.error = `No place called "${loc}"`;
                    return;
                }
                root.locate(hit.latitude, hit.longitude, hit.name);
            });
        } else {
            get("https://ipapi.co/json/", r => root.locate(r.latitude, r.longitude, r.city ?? ""));
        }
    }
    function locate(la: real, lo: real, name: string) {
        lat = la;
        lon = lo;
        place = name;
        fetch();
    }
    function fetch() {
        if (isNaN(lat) || isNaN(lon))
            return;
        const units = imperial ? "&temperature_unit=fahrenheit&wind_speed_unit=mph" : "";
        get(`https://api.open-meteo.com/v1/forecast?latitude=${lat}&longitude=${lon}&timezone=auto&forecast_days=5` + "&current=temperature_2m,apparent_temperature,relative_humidity_2m,weather_code,is_day,wind_speed_10m" + "&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max" + units, r => {
            const c = r.current ?? {};
            root.temp = c.temperature_2m ?? 0;
            root.feels = c.apparent_temperature ?? root.temp;
            root.humidity = c.relative_humidity_2m ?? 0;
            root.wind = c.wind_speed_10m ?? 0;
            root.code = c.weather_code ?? 0;
            root.isDay = (c.is_day ?? 1) === 1;
            const d = r.daily ?? {};
            root.days = (d.time ?? []).map((t, i) => ({
                        date: new Date(t + "T12:00:00"),
                        code: d.weather_code[i],
                        max: d.temperature_2m_max[i],
                        min: d.temperature_2m_min[i],
                        rain: d.precipitation_probability_max?.[i] ?? 0
                    }));
            root.updated = new Date();
            root.error = "";
            root.ready = true;
        });
    }

    // only fetch once something shows the weather
    property int users: 0
    onUsersChanged: if (users > 0 && !ready)
        refresh()
    // a new location / units: look it up again
    property string lastCfg: ""
    onCfgChanged: {
        const s = JSON.stringify(cfg);
        if (s !== lastCfg) {
            const first = lastCfg === "";
            lastCfg = s;
            if (!first && users > 0)
                Qt.callLater(refresh);
        }
    }

    Timer {
        running: root.enabled && root.users > 0
        repeat: true
        interval: Math.max(5, root.cfg.interval ?? 30) * 60000
        onTriggered: root.ready ? root.fetch() : root.refresh()
    }

    IpcHandler {
        target: "weather"

        function refresh(): void {
            root.refresh();
        }
        function get(): string {
            return root.ready ? `${root.place}: ${root.deg(root.temp)}${root.imperial ? "F" : "C"}, ${root.text}` : (root.error || "not loaded");
        }
    }
}
