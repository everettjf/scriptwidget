//
// ScriptWidget
// https://atomsprout.com/scriptwidget
//
// Battery Capsule
//
// The battery charge as a liquid level. Open the widget's Settings in ScriptWidget to pick
// the color, the level that counts as low and whether to show the charging state.
// $settings holds those choices; the defaults come from "settings" in widget.json.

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

// $device.battery() gives { level: 0…1, state: "charging" | "full" | "unplugged" | … }.
// Some systems cannot tell; then level is not a number and the widget says so.
let battery = null;
try {
  battery = $device.battery();
} catch (error) {
  battery = null;
}
const known = battery && typeof battery.level === "number" && battery.level >= 0;
const level = known ? battery.level : 0;
const percent = Math.round(level * 100);

// Below the chosen threshold the liquid turns red, whatever color was picked.
const low = known && percent <= $settings.lowLevel && battery.state !== "charging";
const liquid = low ? "#FF6B5A" : $settings.color;
const stateText = !known
  ? "Not available"
  : battery.state === "charging"
    ? "Charging"
    : battery.state === "full"
      ? "Full"
      : low
        ? "Low battery"
        : "Battery";

$render(
  <zstack frame="max" background={style.panel}>
    <Capsule level={level} liquid={liquid} crest={lighter(liquid)}>
      <vstack alignment="leading" spacing="0">
        <hstack alignment="bottom" spacing="1">
          <text font="title" fontWeight="bold" fontDesign="rounded" color={style.lightInk}>
            {known ? String(percent) : "–"}
          </text>
          <text font="caption" fontWeight="semibold" color={style.lightInk}>
            %
          </text>
        </hstack>
        {$settings.showState ? (
          <text font="caption2" fontWeight="semibold" color={style.lightInk}>
            {stateText}
          </text>
        ) : null}
      </vstack>
    </Capsule>
  </zstack>,
);
