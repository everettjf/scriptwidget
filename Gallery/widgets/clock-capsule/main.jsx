//
// ScriptWidget
// https://atomsprout.com/scriptwidget
//
// Clock Capsule
//
// The time, with a capsule that fills up as the day goes by, and on the medium size the
// offset of a second city. Open the widget's Settings in ScriptWidget to choose the city
// and the color. $settings holds those choices.
// <date date="now" style="time"> keeps the time current between updates; the level is
// redrawn at the times listed under "timeline" in widget.json.

// The colors of the Liquid Capsule style. See docs/widget-themes.md.
const style = {
  panel: $gradient({
    type: "linear",
    colors: ["#1D4450", "#0E1C22"],
    startPoint: "topLeading",
    endPoint: "bottomTrailing",
  }),
  rim: "#2B4650",
  capsule: "#0B1A20",
  // The readout sits on a translucent dark chip (ARGB), so it reads at any level.
  chip: "#B30B1A20",
  lightInk: "#F4F1E8",
  muted: "#9FB3BA",
};

// A lighter shade of a "#RRGGBB" color, for the crest of the wave.
const lighter = (hex) =>
  "#" +
  [1, 3, 5]
    .map((i) => parseInt(hex.slice(i, i + 2), 16))
    .map((value) => Math.round(value + (255 - value) * 0.35))
    .map((value) => value.toString(16).padStart(2, "0"))
    .join("")
    .toUpperCase();

// The capsule with a liquid level, from the Liquid Capsule template. `level` goes from 0
// to 1. The crest is a row of overlapping ellipses on top of a filled rectangle.
const capsule =
  $getenv("widget-size") === "small"
    ? { width: 128, height: 64, wave: 10 }
    : { width: 240, height: 72, wave: 12 };
const Crest = ({ color, shift }) => {
  const bumps = [];
  for (let i = 0; i < Math.ceil(capsule.width / (capsule.wave * 2)) + 2; i++) {
    bumps.push(<ellipse frame={capsule.wave * 2.4 + "," + capsule.wave} color={color} />);
  }
  return (
    <hstack spacing={-capsule.wave * 0.4} frame={capsule.width + "," + capsule.wave + ",leading"}>
      <spacer frame={shift + ",1"} />
      {bumps}
    </hstack>
  );
};
const Surface = ({ color, height, shift }) => (
  <zstack frame={capsule.width + "," + capsule.height}>
    <vstack spacing="0" frame={capsule.width + "," + capsule.height}>
      <spacer />
      <Crest color={color} shift={shift} />
      <spacer frame={"1," + Math.max(height - capsule.wave / 2, 0)} />
    </vstack>
    <vstack spacing="0" frame={capsule.width + "," + capsule.height}>
      <spacer />
      <rect frame={capsule.width + "," + Math.max(height, 0)} color={color} />
    </vstack>
  </zstack>
);
const Capsule = ({ level, liquid, crest, children }) => {
  const fill = Math.round(capsule.height * Math.min(Math.max(level, 0), 1));
  return (
    <zstack
      frame={capsule.width + 8 + "," + (capsule.height + 8)}
      background={style.rim}
      clip="capsule"
    >
      <zstack
        frame={capsule.width + "," + capsule.height}
        background={style.capsule}
        clip="capsule"
      >
        <Surface color={crest} height={fill + capsule.wave * 0.3} shift={capsule.wave} />
        <Surface color={liquid} height={fill} shift={0} />
        <hstack frame={capsule.width + "," + capsule.height} padding="leading,12">
          <vstack padding="6" corner="10" background={style.chip}>
            {children}
          </vstack>
          <spacer />
        </hstack>
      </zstack>
    </zstack>
  );
};

// "timeline-date" is the moment this entry is drawn for; the current time otherwise.
const now = new Date($getenv("timeline-date") || Date.now());
// The share of the local day that has passed, from 0 at midnight to 1.
const level = (now.getHours() * 60 + now.getMinutes()) / 1440;

// The city names of the time zones offered in Settings.
const cities = {
  "America/Los_Angeles": "Los Angeles",
  "America/New_York": "New York",
  "Europe/London": "London",
  "Europe/Paris": "Paris",
  "Asia/Dubai": "Dubai",
  "Asia/Kolkata": "Mumbai",
  "Asia/Shanghai": "Shanghai",
  "Asia/Tokyo": "Tokyo",
  "Australia/Sydney": "Sydney",
};

// How many hours a time zone is ahead of this device, for example "+8 h" or "-3.5 h".
const offset = (zone) => {
  // Intl.DateTimeFormat gives the date and time as a clock in that zone shows them.
  const parts = {};
  for (const part of new Intl.DateTimeFormat("en-US", {
    timeZone: zone,
    hourCycle: "h23",
    year: "numeric",
    month: "numeric",
    day: "numeric",
    hour: "numeric",
    minute: "numeric",
  }).formatToParts(now))
    parts[part.type] = Number(part.value);
  const there = Date.UTC(parts.year, parts.month - 1, parts.day, parts.hour, parts.minute);
  const here = Date.UTC(
    now.getFullYear(),
    now.getMonth(),
    now.getDate(),
    now.getHours(),
    now.getMinutes(),
  );
  // 1800000 ms is half an hour; rounding to it keeps zones like India's exact.
  const hours = Math.round((there - here) / 1800000) / 2;
  return hours === 0 ? "Same time" : `${hours > 0 ? "+" : ""}${hours} h`;
};

const zone = $settings.city === "none" ? null : $settings.city;

$render(
  <zstack frame="max" background={style.panel}>
    <vstack spacing="8">
      <Capsule level={level} liquid={$settings.color} crest={lighter($settings.color)}>
        <vstack alignment="leading" spacing="0">
          <date
            date="now"
            style="time"
            font="title2"
            fontWeight="bold"
            fontDesign="rounded"
            color={style.lightInk}
          />
          <text font="caption2" fontWeight="semibold" color={style.lightInk}>
            {now.toLocaleDateString("en-US", { weekday: "short", day: "numeric", month: "short" })}
          </text>
        </vstack>
      </Capsule>
      {zone && $getenv("widget-size") !== "small" ? (
        <text font="caption" color={style.muted}>
          {`${cities[zone]} · ${offset(zone)}`}
        </text>
      ) : null}
    </vstack>
  </zstack>,
);
