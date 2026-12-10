//
// ScriptWidget
// https://atomsprout.com/scriptwidget
//
// Liquid Capsule
//
// The shared look of the ready-made widgets: a dark panel, a capsule in the middle and a
// liquid level inside it with a wavy top. It is drawn only with stacks, rectangles and
// ellipses, so it looks the same on every system.
// The widget parameter sets the level from 0 to 100, for example "35". Without one it shows 63.

const style = {
  // The panel is a gentle diagonal gradient from teal to near black.
  panel: $gradient({
    type: "linear",
    colors: ["#1D4450", "#0E1C22"],
    startPoint: "topLeading",
    endPoint: "bottomTrailing",
  }),
  rim: "#2B4650",
  capsule: "#0B1A20",
  liquid: "#F5B92E",
  crest: "#FFD866",
  ink: "#1B1405",
  inkMuted: "#5A4410",
};

// Read the level from the widget parameter and keep it between 0 and 1.
const raw = Number.parseFloat($getenv("widget-param"));
const level = Number.isFinite(raw) ? Math.min(Math.max(raw, 0), 100) / 100 : 0.63;

// Capsule sizes for each widget size, in points.
const size = $getenv("widget-size");
const capsule =
  size === "small"
    ? { width: 128, height: 64, wave: 10 }
    : size === "large"
      ? { width: 260, height: 120, wave: 16 }
      : { width: 240, height: 72, wave: 12 };

// One row of ellipses makes the crest of the wave. Each ellipse is a little wider than the
// gap between them, so they touch and leave small valleys.
const Crest = ({ color, shift }) => {
  const count = Math.ceil(capsule.width / (capsule.wave * 2)) + 2;
  const bumps = [];
  for (let i = 0; i < count; i++) {
    bumps.push(<ellipse frame={capsule.wave * 2.4 + "," + capsule.wave} color={color} />);
  }
  return (
    <hstack spacing={-capsule.wave * 0.4} frame={capsule.width + "," + capsule.wave + ",leading"}>
      <spacer frame={shift + ",1"} />
      {bumps}
    </hstack>
  );
};

// The liquid: a filled rectangle up to the level, with the crest centered on its top edge,
// so the rectangle covers the lower half of every bump. A second, lighter crest a little
// higher and shifted by half a bump gives the surface some depth.
const fill = Math.round(capsule.height * level);
// A spacer at the top of each column pushes its content to the bottom of the capsule.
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
const Liquid = () => (
  <zstack frame={capsule.width + "," + capsule.height}>
    <Surface color={style.crest} height={fill + capsule.wave * 0.3} shift={capsule.wave} />
    <Surface color={style.liquid} height={fill} shift={0} />
  </zstack>
);

const percent = Math.round(level * 100);

$render(
  <zstack frame="max" background={style.panel}>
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
        <Liquid />
        <hstack frame={capsule.width + "," + capsule.height} padding="leading,18">
          <vstack alignment="leading" spacing="0">
            <hstack alignment="bottom" spacing="1">
              <text font="title" fontWeight="bold" fontDesign="rounded" color={style.ink}>
                {String(percent)}
              </text>
              <text font="caption" fontWeight="semibold" color={style.ink}>
                %
              </text>
            </hstack>
            <text font="caption2" fontWeight="semibold" color={style.inkMuted}>
              Level
            </text>
          </vstack>
          <spacer />
        </hstack>
      </zstack>
    </zstack>
  </zstack>,
);
