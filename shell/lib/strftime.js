.pragma library

// strftime-style date formatting (same codes as Lua's os.date), using the Qt
// locale for day/month names. Supported: %a %A %b %B %d %e %H %I %k %l %M %S
// %p %P %y %Y %m %j %u %w %F %T %R %D %n %t %%
function pad(n, w, c) {
    let s = String(n);
    while (s.length < w) s = (c ?? "0") + s;
    return s;
}

function format(fmt, date, localeName) {
    if (!fmt) return "";
    const loc = localeName ? Qt.locale(localeName) : Qt.locale();
    const LONG = 0, SHORT = 1; // Locale.LongFormat / Locale.ShortFormat
    const h = date.getHours();
    const start = new Date(date.getFullYear(), 0, 1);
    const doy = Math.floor((date - start) / 86400000) + 1;

    return fmt.replace(/%([a-zA-Z%])/g, (m, c) => {
        switch (c) {
        case "a": return loc.dayName(date.getDay(), SHORT);
        case "A": return loc.dayName(date.getDay(), LONG);
        case "b": case "h": return loc.monthName(date.getMonth(), SHORT);
        case "B": return loc.monthName(date.getMonth(), LONG);
        case "d": return pad(date.getDate(), 2);
        case "e": return pad(date.getDate(), 2, " ");
        case "H": return pad(h, 2);
        case "k": return pad(h, 2, " ");
        case "I": return pad(h % 12 || 12, 2);
        case "l": return pad(h % 12 || 12, 2, " ");
        case "M": return pad(date.getMinutes(), 2);
        case "S": return pad(date.getSeconds(), 2);
        case "p": return h < 12 ? "AM" : "PM";
        case "P": return h < 12 ? "am" : "pm";
        case "y": return pad(date.getFullYear() % 100, 2);
        case "Y": return String(date.getFullYear());
        case "m": return pad(date.getMonth() + 1, 2);
        case "j": return pad(doy, 3);
        case "u": return String(date.getDay() || 7);
        case "w": return String(date.getDay());
        case "F": return format("%Y-%m-%d", date, localeName);
        case "T": return format("%H:%M:%S", date, localeName);
        case "R": return format("%H:%M", date, localeName);
        case "D": return format("%m/%d/%y", date, localeName);
        case "n": return "\n";
        case "t": return "\t";
        case "%": return "%";
        default: return m;
        }
    });
}

// Whether a format needs a per-second clock.
function needsSeconds(fmt) {
    return /%[STrc]/.test(fmt ?? "");
}
