//
// ScriptWidget
// https://atomsprout.com/scriptwidget
//
// Bluetooth Capsule
//
// The battery of a connected accessory, such as a mouse, a keyboard or a trackpad, as a
// liquid level. By default the capsule shows the accessory with the lowest battery; the
// medium size lists the others under it. Open the widget's Settings in ScriptWidget to
// name an accessory, choose the low level and the color. $settings holds them.
//
// $bluetooth needs the "bluetooth" permission in widget.json. It reads Apple keyboards,
// mice and trackpads on the Mac, input devices on Android and accessories in sysfs on
// Linux. No system lets a widget read AirPods, and iPhone, iPad and Windows cannot read
// accessory batteries at all, so the widget says so there.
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

// The battery of an accessory from 0 to 1. Headphones may report the left and the right
// side separately: the lower one counts. The case is left out.
const levelOf = (item) => {
  const { level, left, right } = item.battery;
  if (level !== undefined) return level;
  const sides = [left, right].filter((value) => value !== undefined);
  return sides.length > 0 ? Math.min(...sides) : item.battery.case;
};

// A level as a whole percentage, for example "62%". A lightning sign marks charging.
const percent = (level) => `${Math.round(level * 100)}%`;

// What to show: the chosen accessory with its level, the others, and a message when
// there is nothing to show.
let shown = null;
let others = [];
let message = "";
if (!$bluetooth.isAvailable()) {
  message = "Not available on this device.";
} else {
  try {
    const { status, items } = await $bluetooth.devices();
    // The lowest battery first.
    const sorted = items.slice().sort((a, b) => levelOf(a) - levelOf(b));
    const wanted = $settings.accessory.trim().toLowerCase();
    shown =
      wanted === "" ? sorted[0] : sorted.find((item) => item.name.toLowerCase().includes(wanted));
    others = sorted.filter((item) => item !== shown);
    if (status === "off") message = "Bluetooth is off.";
    else if (items.length === 0) message = "No accessory reports a battery.";
    else if (!shown) message = `No accessory named "${$settings.accessory.trim()}".`;
  } catch (error) {
    message = "Accessory batteries are not available.";
  }
}

const level = shown ? levelOf(shown) : 0;
// Below the low level the liquid turns red as a warning.
const liquid = shown && level * 100 < $settings.lowLevel ? "#FF6B5A" : $settings.color;
const small = $getenv("widget-size") === "small";

// A name shortened to fit the chip, for example "Magic Keyboa…".
const fit = (name, length) => (name.length > length ? name.slice(0, length - 1) + "…" : name);

// One other accessory: a muted name over its level.
const Other = ({ item }) => (
  <vstack spacing="1" alignment="leading">
    <text font="caption2" color={style.muted}>
      {fit(item.name, 14)}
    </text>
    <text font="caption" fontWeight="semibold" color={style.lightInk}>
      {percent(levelOf(item)) + (item.charging ? " ⚡" : "")}
    </text>
  </vstack>
);

$render(
  <zstack frame="max" background={style.panel}>
    <vstack spacing="8">
      <Capsule level={level} liquid={liquid} crest={lighter(liquid)}>
        {shown ? (
          <vstack alignment="leading" spacing="0">
            <hstack alignment="bottom" spacing="1">
              <text font="title" fontWeight="bold" fontDesign="rounded" color={style.lightInk}>
                {String(Math.round(level * 100))}
              </text>
              <text font="caption" color={style.lightInk} padding="bottom,5">
                %
              </text>
            </hstack>
            <text font="caption2" fontWeight="semibold" color={style.lightInk}>
              {fit(shown.name, small ? 11 : 18) + (shown.charging ? " ⚡" : "")}
            </text>
          </vstack>
        ) : (
          <text
            font="caption2"
            fontWeight="semibold"
            color={style.lightInk}
            frame={small ? "84,44,leading" : "170,44,leading"}
          >
            {message}
          </text>
        )}
      </Capsule>
      {small || others.length === 0 ? null : (
        <hstack spacing="18">
          {others.slice(0, 3).map((item) => (
            <Other item={item} />
          ))}
        </hstack>
      )}
    </vstack>
  </zstack>,
);
