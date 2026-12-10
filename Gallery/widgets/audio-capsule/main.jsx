//
// ScriptWidget
// https://atomsprout.com/scriptwidget
//
// Audio Capsule
//
// The volume of the device sound plays on now, as a liquid level, with the device's name.
// Open the widget's Settings in ScriptWidget to pick the color. $settings holds it.
// $system.audioOutput() only reads the output and needs no permission. A widget cannot
// switch the output or change the volume: on a Mac, a tap opens the Audio Output page of
// Desktop Tools in the ScriptWidget app, where you can.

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
  // The liquid of a muted output.
  silent: "#5B6B70",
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
const small = $getenv("widget-size") === "small";
const capsule = small ? { width: 128, height: 64, wave: 10 } : { width: 240, height: 72, wave: 12 };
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

// The kinds $system.audioOutput() reports, as words.
const kindNames = {
  speaker: "Speakers",
  headphones: "Headphones",
  bluetooth: "Bluetooth",
  usb: "USB",
  hdmi: "Display",
  airplay: "AirPlay",
  other: "Other",
};

// A long device name cut to fit on one line.
const shorten = (text, length) => (text.length > length ? text.slice(0, length - 1) + "…" : text);

// Read the output. supports() is false on systems that cannot tell (Windows) and on
// runtimes older than 1.10, which do not have audioOutput() at all.
let output = null;
let problem = null;
if (!$system.supports("audioOutput")) {
  problem = "Audio output is not available here.";
} else {
  try {
    // null when there is no output device.
    output = $system.audioOutput();
    if (output === null) problem = "No audio output.";
  } catch (error) {
    problem = "Audio output is not available here.";
  }
}

// The level is the volume, from 0 to 1. Some outputs (often HDMI) have no volume the
// system reports: their volume is null and the capsule stays empty.
const level = output && output.volume !== null ? output.volume : 0;
const liquid = output && output.muted ? style.silent : $settings.color;
let reading = "—";
if (output && output.muted) reading = "Muted";
else if (output && output.volume !== null) reading = String(Math.round(output.volume * 100));
else if (output) reading = "Fixed";
const isNumber = /^[0-9]+$/.test(reading);

// One fact: a muted label over a value.
const Fact = ({ label, value }) => (
  <vstack spacing="1">
    <text font="caption2" color={style.muted}>
      {label}
    </text>
    <text font="caption" fontWeight="semibold" color={style.lightInk}>
      {value}
    </text>
  </vstack>
);

const content = (
  <vstack spacing="8">
    <Capsule level={level} liquid={liquid} crest={lighter(liquid)}>
      <vstack alignment="leading" spacing="0">
        <hstack alignment="bottom" spacing="1">
          <text font="title" fontWeight="bold" fontDesign="rounded" color={style.lightInk}>
            {reading}
          </text>
          {isNumber ? (
            <text font="caption" color={style.lightInk} padding="bottom,5">
              %
            </text>
          ) : null}
        </hstack>
        <text font="caption2" fontWeight="semibold" color={style.lightInk}>
          Volume
        </text>
      </vstack>
    </Capsule>
    {problem ? (
      <text font="caption" color={style.muted}>
        {problem}
      </text>
    ) : small ? (
      <text font="caption" fontWeight="semibold" color={style.lightInk}>
        {shorten(output.name, 20)}
      </text>
    ) : (
      <hstack spacing="18">
        <Fact label="Output" value={shorten(output.name, 30)} />
        <Fact label="Type" value={kindNames[output.kind] || "Other"} />
      </hstack>
    )}
  </vstack>
);

// On a Mac a tap opens the Audio Output page of Desktop Tools. Elsewhere a tap opens the
// app as usual.
if ($system.platform() === "macos") {
  $render(
    <zstack
      frame="max"
      background={style.panel}
      linkurl="scriptwidget://desktop-tools/audio-output"
    >
      {content}
    </zstack>,
  );
} else {
  $render(
    <zstack frame="max" background={style.panel}>
      {content}
    </zstack>,
  );
}
