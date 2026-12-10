//
// ScriptWidget
// https://atomsprout.com/scriptwidget
//
// Shortcuts Capsule
//
// Up to three Shortcuts, each a capsule button that runs it. Open the widget's Settings in
// ScriptWidget and type the names of your Shortcuts exactly as they appear in the Shortcuts
// app. $settings holds those names. The small size shows the first one.
// A tap opens Apple's shortcuts://run-shortcut link, so this works on iPhone, iPad and Mac.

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

// The Shortcuts that have a name, in order.
const names = [$settings.first, $settings.second, $settings.third]
  .map((name) => name.trim())
  .filter(Boolean);
const small = $getenv("widget-size") === "small";
const shown = small ? names.slice(0, 1) : names;

// The link that runs a Shortcut by its name. encodeURIComponent makes spaces and other
// characters safe inside a link.
const runLink = (name) => `shortcuts://run-shortcut?name=${encodeURIComponent(name)}`;

// One button: a capsule in the button color with a lighter rim, a play symbol and the
// Shortcut's name. Small shows one wide button; medium three side by side.
const Button = ({ name }) => {
  const width = small ? 136 : 92;
  return (
    <link url={runLink(name)}>
      <zstack frame={`${width},64`} background={lighter($settings.color)} clip="capsule">
        <vstack
          spacing="2"
          frame={`${width - 6},58`}
          background={$settings.color}
          clip="capsule"
          padding="horizontal,8"
        >
          <icon systemName="play.fill" size="12" color={style.capsule} />
          <text font="caption" fontWeight="semibold" color={style.capsule}>
            {name}
          </text>
        </vstack>
      </zstack>
    </link>
  );
};

$render(
  <vstack frame="max" spacing="10" padding="14" background={style.panel}>
    <text font="caption" fontWeight="semibold" color={style.muted} frame="max,leading">
      Shortcuts
    </text>
    <spacer />
    {shown.length ? (
      <hstack spacing="8">
        {shown.map((name) => (
          <Button name={name} />
        ))}
      </hstack>
    ) : (
      <text font="caption" color={style.lightInk}>
        Type the names of your Shortcuts in this widget's Settings.
      </text>
    )}
    <spacer />
  </vstack>,
);
