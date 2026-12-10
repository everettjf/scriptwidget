//
// ScriptWidget
// https://atomsprout.com/scriptwidget
//
// Agenda Capsule
//
// Your next event today, and how much of today's events are behind you: the capsule fills
// up as the day's events pass. Open the widget's Settings in ScriptWidget to choose one
// calendar (or leave it empty for all) and the color. $settings holds those choices.
// widget.json declares the "calendar" permission; Calendar access itself is allowed once
// in the ScriptWidget app.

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

const small = $getenv("widget-size") === "small";
// "timeline-date" is the moment this entry is drawn for; the current time otherwise.
const now = new Date($getenv("timeline-date") || Date.now());

// "hh:mm" in 24-hour time for an event's start.
const clock = (date) =>
  `${String(date.getHours()).padStart(2, "0")}:${String(date.getMinutes()).padStart(2, "0")}`;

// Read today's events. Each way it can go wrong sets a message instead of stopping the script.
let events = [];
let message = "";
let needsAccess = false;
try {
  if (!$calendar.isAvailable()) message = "Calendar is not available on this device.";
  else if ($calendar.authorizationStatus() !== "authorized") {
    message = "Allow Calendar access in ScriptWidget.";
    needsAccess = true;
  } else {
    // Today's events, up to 20. A calendar chosen in Settings narrows the read to it.
    const options = { limit: 20, maxAgeSeconds: 60 };
    if ($settings.calendar) options.calendarIDs = [$settings.calendar];
    const result = await $calendar.events(options);
    // All-day events have no time to count down to, so they are left out.
    events = (result.items || []).filter((event) => !event.allDay);
    if (!events.length) message = "Nothing else today.";
  }
} catch (error) {
  message = "Calendar could not load. Open ScriptWidget to check access.";
  needsAccess = true;
}

// The next event is the first one that has not ended; done counts the ones that have.
const next = events.find((event) => new Date(event.end) > now);
const done = events.filter((event) => new Date(event.end) <= now).length;
// With no timed events the capsule is empty.
const level = events.length ? done / events.length : 0;
if (events.length && !next) message = "All done for today.";

// The readout: the next event's start time, or a count of finished events.
const readout =
  message && !events.length ? (
    <vstack alignment="leading" spacing="0">
      <text font="title2" fontWeight="bold" fontDesign="rounded" color={style.lightInk}>
        Today
      </text>
    </vstack>
  ) : next ? (
    <vstack alignment="leading" spacing="0">
      <text font="title2" fontWeight="bold" fontDesign="rounded" color={style.lightInk}>
        {clock(new Date(next.start))}
      </text>
      <text font="caption2" fontWeight="semibold" color={style.lightInk}>
        Next
      </text>
    </vstack>
  ) : (
    <vstack alignment="leading" spacing="0">
      <text font="title2" fontWeight="bold" fontDesign="rounded" color={style.lightInk}>
        {`${done}/${events.length}`}
      </text>
      <text font="caption2" fontWeight="semibold" color={style.lightInk}>
        Events
      </text>
    </vstack>
  );

$render(
  <zstack frame="max" background={style.panel}>
    <vstack spacing="8" padding="12">
      <Capsule level={level} liquid={$settings.color} crest={lighter($settings.color)}>
        {readout}
      </Capsule>
      {next ? (
        <vstack spacing="2">
          <text font="subheadline" fontWeight="semibold" color={style.lightInk}>
            {next.title || "Untitled event"}
          </text>
          {small ? null : (
            <text font="caption" color={style.muted}>
              {`${clock(new Date(next.start))} – ${clock(new Date(next.end))} · ${events.length - done} left today`}
            </text>
          )}
        </vstack>
      ) : (
        <text font="caption" color={style.muted}>
          {message}
        </text>
      )}
      {/* Without access, a link that opens the Calendar access settings of ScriptWidget. */}
      {needsAccess ? (
        <link url="scriptwidget://calendar-access">
          <text font="caption" color={$settings.color}>
            Open ScriptWidget
          </text>
        </link>
      ) : null}
    </vstack>
  </zstack>,
);
