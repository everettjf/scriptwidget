//
// ScriptWidget
// https://atomsprout.com/scriptwidget
//
// Week Capsule
//
// Today's date like a calendar page, and the days of this week. The capsule fills up as
// the week goes by. Open the widget's Settings in ScriptWidget to choose the first day of
// the week and the color. $settings holds those choices.
// widget.json asks for an update at midnight ("timeline"), so the day changes on time.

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
const names = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"];
const months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];

// The first day of the week: 0 is Sunday, 1 is Monday.
const first = $settings.weekStart === "sunday" ? 0 : 1;
// How many days of this week have started, counting today: 1 to 7.
const index = (now.getDay() - first + 7) % 7;
// The level counts the hours too, so Wednesday noon of a Monday week is a little under half.
const level = (index + (now.getHours() + now.getMinutes() / 60) / 24) / 7;

// The seven days of this week, starting from the first day.
const days = [];
for (let i = 0; i < 7; i++) {
  const day = new Date(now.getFullYear(), now.getMonth(), now.getDate() - index + i);
  days.push({ name: names[day.getDay()].slice(0, 1), date: day.getDate(), today: i === index });
}

// One day of the strip: the letter and the date; today is drawn in the liquid color.
const Day = ({ day }) => (
  <vstack spacing="2" frame="22,30">
    <text font="caption2" color={style.muted}>
      {day.name}
    </text>
    <text
      font="caption"
      fontWeight={day.today ? "bold" : "regular"}
      color={day.today ? $settings.color : style.lightInk}
    >
      {String(day.date)}
    </text>
  </vstack>
);

$render(
  <zstack frame="max" background={style.panel}>
    <vstack spacing="8">
      <Capsule level={level} liquid={$settings.color} crest={lighter($settings.color)}>
        <vstack alignment="leading" spacing="0">
          <text font="title" fontWeight="bold" fontDesign="rounded" color={style.lightInk}>
            {String(now.getDate())}
          </text>
          <text font="caption2" fontWeight="semibold" color={style.lightInk}>
            {names[now.getDay()] + " · " + months[now.getMonth()]}
          </text>
        </vstack>
      </Capsule>
      {$getenv("widget-size") === "small" ? null : (
        <hstack spacing="10">
          {days.map((day) => (
            <Day day={day} />
          ))}
        </hstack>
      )}
    </vstack>
  </zstack>,
);
