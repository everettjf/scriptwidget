//
// ScriptWidget
// https://atomsprout.com/scriptwidget
//
// Countdown Capsule
//
// Days left until a date. The capsule fills up as the day comes closer. Open the widget's
// Settings in ScriptWidget to set the title, the date, the color and whether it repeats
// every year. $settings holds those choices.
// widget.json asks for an update at midnight ("timeline"), so the count changes each day.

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
const today = new Date(now.getFullYear(), now.getMonth(), now.getDate());

// The date setting is text such as "2026-12-25". Read it as a date in local time.
const target = (() => {
  if (!$settings.date) return null;
  const [year, month, day] = $settings.date.split("-").map(Number);
  let date = new Date(year, month - 1, day);
  // A yearly date that has passed moves to the same day next year.
  if ($settings.yearly) {
    date = new Date(today.getFullYear(), month - 1, day);
    if (date < today) date = new Date(today.getFullYear() + 1, month - 1, day);
  }
  return date;
})();

// Whole days between today and the date. Rounding hides daylight saving changes.
const days = target ? Math.round((target - today) / 86400000) : null;
// The capsule is empty a year before and full on the day.
const level = days === null ? 0 : days <= 0 ? 1 : Math.max(0, 1 - days / 365);
const number = days === null ? "–" : String(Math.abs(days));
const caption =
  days === null
    ? "Pick a date in Settings"
    : days === 0
      ? "Today"
      : days > 0
        ? days === 1
          ? "day left"
          : "days left"
        : days === -1
          ? "day ago"
          : "days ago";

$render(
  <zstack frame="max" background={style.panel}>
    <vstack spacing="8">
      <text font="caption" fontWeight="semibold" color={style.muted}>
        {$settings.title}
      </text>
      <Capsule level={level} liquid={$settings.color} crest={lighter($settings.color)}>
        <vstack alignment="leading" spacing="0">
          <text font="title" fontWeight="bold" fontDesign="rounded" color={style.lightInk}>
            {number}
          </text>
          <text font="caption2" fontWeight="semibold" color={style.lightInk}>
            {caption}
          </text>
        </vstack>
      </Capsule>
    </vstack>
  </zstack>,
);
