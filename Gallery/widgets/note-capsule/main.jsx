//
// ScriptWidget
// https://atomsprout.com/scriptwidget
//
// Note Capsule
//
// A short note on your Home Screen. Write it in the widget's Settings in ScriptWidget and
// pick a title and a color there. $settings holds the note, so no code needs changing.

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

const small = $getenv("widget-size") === "small";
const note = $settings.note.trim();

$render(
  <vstack frame="max" alignment="leading" spacing="8" padding="14" background={style.panel}>
    {/* The title sits on a small capsule tag in the note's color; the spacer keeps it left. */}
    <hstack>
      <hstack padding="horizontal,10" background={$settings.color} clip="capsule">
        <hstack spacing="6" padding="vertical,5">
          <icon systemName="note.text" size="11" color={style.capsule} />
          <text font="caption" fontWeight="semibold" color={style.capsule}>
            {$settings.title || "Note"}
          </text>
        </hstack>
      </hstack>
      <spacer />
    </hstack>
    <text
      frame="max,leading"
      font={small ? "subheadline" : "body"}
      fontWeight="medium"
      color={note ? style.lightInk : style.muted}
    >
      {note || "Write a note in this widget's Settings."}
    </text>
    <spacer />
  </vstack>,
);
