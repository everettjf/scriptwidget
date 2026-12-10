// Open the native Mac tools. In a small widget, the parameter can choose a single tool:
// launcher, system, music, audio-output, translation, or appearance.
const tools = [
  { id: "launcher", title: "Launcher", icon: "square.grid.2x2" },
  { id: "system", title: "System", icon: "cpu" },
  { id: "music", title: "Music", icon: "music.note" },
  { id: "audio-output", title: "Output", icon: "speaker.wave.2" },
  { id: "translation", title: "Translate", icon: "translate" },
  { id: "appearance", title: "Appearance", icon: "sparkles" },
];

const small = $getenv("widget-size") === "small";
const chosen = tools.find((tool) => tool.id === ($getenv("widget-param") || "").trim()) || tools[0];
const dark = $device.isdarkmode();
const background = dark ? "#213146" : "#E9F2FC";
const accent = dark ? "#A7DDFF" : "#174E78";
const destination = (tool) => "scriptwidget://desktop-tools/" + tool.id;
const Tile = ({ tool }) => (
  <link url={destination(tool)}>
    <vstack padding="4" spacing="4">
      <icon systemName={tool.icon} size="20" color={accent} />
      <text font="caption2" color={accent}>
        {tool.title}
      </text>
    </vstack>
  </link>
);
if ($system.platform() !== "macos") {
  $render(
    <vstack frame="max" padding="14" spacing="8" background={background}>
      <icon systemName="desktopcomputer" size="22" color={accent} />
      <text font="caption" color={accent}>
        Desktop Tools opens on Mac.
      </text>
    </vstack>,
  );
} else {
  $render(
    <vstack
      frame="max"
      padding="10"
      spacing="9"
      background={background}
      linkurl={destination(chosen)}
    >
      <text font="headline" color={accent}>
        Desktop Tools
      </text>
      {small ? (
        <Tile tool={chosen} />
      ) : (
        // Two rows of three, so six labels fit side by side on the medium size.
        <vstack spacing="2">
          {[tools.slice(0, 3), tools.slice(3)].map((row) => (
            <hstack spacing="10">
              {row.map((tool) => (
                <Tile tool={tool} />
              ))}
            </hstack>
          ))}
        </vstack>
      )}
    </vstack>,
  );
}
