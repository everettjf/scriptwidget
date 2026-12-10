//
// ScriptWidget
// https://atomsprout.com/scriptwidget
//
// Weather Capsule
//
// The temperature as a liquid level, on a panel that follows the sky: blue when it is
// clear, grey when it is cloudy or raining, dark at night. Open the widget's Settings in
// ScriptWidget to pick the city and the unit. $settings holds those choices.
// The forecast comes from MET Norway through $weather, which needs the "weather" and
// "network" permissions and the api.met.no domain in widget.json, and Weather access in
// the widget's System Access.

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

// Short names for MET Norway's sky codes, such as "partlycloudy_day".
const describe = (code) => {
  const sky = String(code || "");
  if (sky.includes("thunder")) return { label: "Thunder", kind: "rain" };
  if (sky.includes("snow") || sky.includes("sleet")) return { label: "Snow", kind: "snow" };
  if (sky.includes("rain")) return { label: "Rain", kind: "rain" };
  if (sky.includes("fog")) return { label: "Fog", kind: "cloud" };
  if (sky.startsWith("cloudy")) return { label: "Cloudy", kind: "cloud" };
  if (sky.startsWith("partlycloudy")) return { label: "Partly cloudy", kind: "clear" };
  if (sky.startsWith("fair")) return { label: "Fair", kind: "clear" };
  return { label: "Clear", kind: "clear" };
};

// Panel colors for each kind of sky, and for the night.
const skies = {
  clear: ["#2F80C8", "#123E6B"],
  cloud: ["#55636E", "#2A333A"],
  rain: ["#34495E", "#16222C"],
  snow: ["#7C93A8", "#3A4D5E"],
  night: ["#1B2240", "#090D1F"],
};
const panel = (kind) =>
  $gradient({ type: "linear", colors: skies[kind], startPoint: "top", endPoint: "bottom" });

// One line of text on the panel, for messages.
const Message = ({ title, detail }) => (
  <vstack frame="max" spacing="4" padding="14" background={style.panel}>
    <text font="headline" color={style.lightInk}>
      {title}
    </text>
    <text font="caption" color={style.muted}>
      {detail}
    </text>
  </vstack>
);

const size = $getenv("widget-size");
const city = $settings.city;
if (!city) {
  $render(<Message title="Weather" detail="Pick a city in this widget's Settings." />);
} else {
  try {
    const forecast = await $weather.forecast({
      latitude: city.latitude,
      longitude: city.longitude,
      hours: 6,
    });
    const now = forecast.hours[0];
    const sky = describe(now.condition);
    const night = String(now.condition || "").endsWith("_night");
    const celsius = now.temperatureC;
    const shown = $settings.unit === "f" ? (celsius * 9) / 5 + 32 : celsius;
    // The liquid shows the temperature from -10 °C (empty) to 40 °C (full).
    const level = (celsius + 10) / 50;
    // Warm water is amber, cold water is blue.
    const liquid = celsius >= 15 ? "#F5B92E" : "#5AC8FA";
    // The highest and lowest of the next hours, for the medium size.
    const temperatures = forecast.hours.map((hour) => hour.temperatureC);
    const unit = (value) => Math.round($settings.unit === "f" ? (value * 9) / 5 + 32 : value) + "°";

    $render(
      <zstack frame="max" background={panel(night ? "night" : sky.kind)}>
        <vstack spacing="6">
          <hstack frame={capsule.width + 8 + ",16"}>
            <text font="caption" fontWeight="semibold" color={style.lightInk}>
              {city.name}
            </text>
            <spacer />
            {size === "small" ? null : (
              <text font="caption" color={style.lightInk}>
                {"H " + unit(Math.max(...temperatures)) + "  L " + unit(Math.min(...temperatures))}
              </text>
            )}
          </hstack>
          <Capsule level={level} liquid={liquid} crest={lighter(liquid)}>
            <vstack alignment="leading" spacing="0">
              <text font="title" fontWeight="bold" fontDesign="rounded" color={style.lightInk}>
                {Math.round(shown) + "°"}
              </text>
              <text font="caption2" fontWeight="semibold" color={style.lightInk}>
                {sky.label}
              </text>
            </vstack>
          </Capsule>
          {/* MET Norway asks for credit wherever its forecast is shown. */}
          <link url={forecast.attribution.url}>
            <text font="caption2" color={style.muted}>
              {forecast.isStale ? "Saved forecast · MET Norway" : "MET Norway"}
            </text>
          </link>
        </vstack>
      </zstack>,
    );
  } catch (error) {
    console.error(String(error));
    $render(
      <Message
        title="Weather"
        detail="Allow Weather in this widget's System Access, then try again."
      />,
    );
  }
}
