//
// ScriptWidget
// https://atomsprout.com/scriptwidget
//
// System Capsule
//
// How full the storage is, or how busy the CPU is, as a liquid level, and on the medium
// size the CPU, the network, the memory, the thermal state and the time since the last
// restart. Open the widget's Settings in ScriptWidget to choose which of these to show and
// the color. $settings holds them. These are read-only facts about the device and need no
// permission.
//
// The CPU and the network are measured on the Mac, Windows and Linux only.
// $system.supports() tells the script whether it can ask, so on iPhone, iPad and Android
// the capsule shows the storage and those two facts are left out. A widget shows the
// values from when it was last refreshed, not a live reading.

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

// A byte count as GB with no decimals above 100, for example "64 GB" or "7.5 GB".
const gigabytes = (bytes) => {
  const value = bytes / 1e9;
  return `${value >= 100 ? Math.round(value) : value.toFixed(1)} GB`;
};

// A speed in bytes per second, short, for example "1.3M" or "240K".
const rate = (bytesPerSecond) => {
  if (bytesPerSecond >= 1e6) return `${(bytesPerSecond / 1e6).toFixed(1)}M`;
  if (bytesPerSecond >= 1e3) return `${Math.round(bytesPerSecond / 1e3)}K`;
  return `${Math.round(bytesPerSecond)}B`;
};

// What this system can measure.
const hasCpu = $system.supports("cpuUsage");
const hasNetwork = $system.supports("networkThroughput");

// The capsule shows the CPU only where it can be measured.
const gauge = $settings.gauge === "cpu" && hasCpu ? "CPU" : "Storage";

// Read everything in one try block: a system may not offer a value.
let level = 0;
let facts = [];
try {
  const total = $device.totalDiskSpace();
  const free = $device.freeDiskSpace();
  // cpuUsage() is the busy share of the whole machine, from 0 to 1.
  const cpu = hasCpu ? $system.cpuUsage() : 0;
  // The level goes from 0 to 1: the CPU, or the used share of the storage.
  level = gauge === "CPU" ? cpu : total > 0 ? (total - free) / total : 0;
  if ($settings.showCpu && hasCpu && gauge !== "CPU") {
    facts.push(["CPU", `${Math.round(cpu * 100)}%`]);
  }
  if ($settings.showNetwork && hasNetwork) {
    // Down is what arrives, up is what leaves, per second.
    const network = $system.networkThroughput();
    facts.push([
      "Network",
      `↓${rate(network.receivedBytesPerSecond)} ↑${rate(network.sentBytesPerSecond)}`,
    ]);
  }
  facts.push(["Free", gigabytes(free)]);
  if ($settings.showMemory) facts.push(["Memory", gigabytes($system.memory().physical)]);
  // thermalState() is "nominal", "fair", "serious" or "critical".
  if ($settings.showThermal) {
    const state = $system.thermalState();
    facts.push(["Thermal", state.charAt(0).toUpperCase() + state.slice(1)]);
  }
  if ($settings.showUptime) {
    // systemUptime() is in seconds; 86400 seconds is a day.
    const seconds = $system.systemUptime();
    facts.push([
      "Up",
      seconds >= 86400 ? `${Math.floor(seconds / 86400)} d` : `${Math.floor(seconds / 3600)} h`,
    ]);
  }
} catch (error) {
  facts = [["", "Not available here."]];
}

// Above 90 % the liquid turns red as a warning.
const liquid = level > 0.9 ? "#FF6B5A" : $settings.color;

// More than four facts do not fit in one row, so they go in rows of three.
const rows = [];
const perRow = facts.length > 4 ? 3 : 4;
for (let i = 0; i < facts.length; i += perRow) rows.push(facts.slice(i, i + perRow));

// One fact: a muted label over a value. In rows of three each fact gets a fixed width,
// so the columns line up.
const Fact = ({ fact }) => (
  <vstack spacing="1" alignment="leading" frame={perRow === 3 ? "100,30,leading" : null}>
    <text font="caption2" color={style.muted}>
      {fact[0]}
    </text>
    <text font="caption" fontWeight="semibold" color={style.lightInk}>
      {fact[1]}
    </text>
  </vstack>
);

$render(
  <zstack frame="max" background={style.panel}>
    <vstack spacing="8">
      <Capsule level={level} liquid={liquid} crest={lighter(liquid)}>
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
            {gauge}
          </text>
        </vstack>
      </Capsule>
      {$getenv("widget-size") === "small" ? null : (
        <vstack alignment="leading" spacing="4">
          {rows.map((row) => (
            <hstack spacing={perRow === 3 ? 6 : 18}>
              {row.map((fact) => (
                <Fact fact={fact} />
              ))}
            </hstack>
          ))}
        </vstack>
      )}
    </vstack>
  </zstack>,
);
