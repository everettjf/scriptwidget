//
// ScriptWidget
// https://atomsprout.com/scriptwidget
//
// Timer Capsule
//
// A countdown timer: tap Start and the clock runs down in the capsule; tap Reset to stop.
// Open the widget's Settings in ScriptWidget to choose the length, the label and the color.
// The end time is saved with $storage, so widget.json declares the "storage" permission,
// and the two buttons need the "actions" in widget.json.
// The time text counts by itself (<date style="timer">); the liquid level is updated only
// when the widget is drawn again. Widgets cannot ask to be drawn at the end of the timer,
// so after zero the clock may count on until the next update, which then shows "Done".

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

// The end of the running timer, in milliseconds since 1970, or nothing when stopped.
const endKey = "timer.end";
const minutes = $settings.minutes;

// The functions named by "actions" in widget.json. A tap on a <button> runs them.
function start() {
  $storage.setString(endKey, String(Date.now() + minutes * 60000));
  $render(<text>Timer started</text>);
}
function reset() {
  $storage.remove(endKey);
  $render(<text>Timer reset</text>);
}

const size = $getenv("widget-size");
// A tap runs this script with the size "action": draw no widget then.
if (size !== "action" && size !== "function") {
  const now = Number(new Date($getenv("timeline-date") || Date.now()));
  const end = Number($storage.getString(endKey)) || 0;
  const running = end > now;
  const finished = end > 0 && end <= now;
  // Full when started, empty at the end.
  const level = running ? (end - now) / (minutes * 60000) : finished ? 0 : 1;

  const Button = ({ action, title }) => (
    <button actionID={action}>
      <text font="caption" fontWeight="semibold" color={style.lightInk}>
        {title}
      </text>
    </button>
  );

  $render(
    <zstack frame="max" background={style.panel}>
      <vstack spacing="8">
        <Capsule level={level} liquid={$settings.color} crest={lighter($settings.color)}>
          <vstack alignment="leading" spacing="0">
            {running ? (
              <date
                date={new Date(end).toISOString()}
                style="timer"
                font="title2"
                fontWeight="bold"
                fontDesign="rounded"
                color={style.lightInk}
              />
            ) : (
              <text font="title2" fontWeight="bold" fontDesign="rounded" color={style.lightInk}>
                {finished ? "Done" : minutes + ":00"}
              </text>
            )}
            <text font="caption2" fontWeight="semibold" color={style.lightInk}>
              {$settings.label}
            </text>
          </vstack>
        </Capsule>
        <hstack spacing="18">
          {running ? null : <Button action="start" title="Start" />}
          {running || finished ? <Button action="reset" title="Reset" /> : null}
        </hstack>
      </vstack>
    </zstack>,
  );
}
