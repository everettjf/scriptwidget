// Animation Aquarium · all three pictures live in this widget's image folder.
const family = $getenv("widget-size");
const swing = (direction, duration, distance) =>
  $animation({ type: "swing", direction, duration, distance });

// Padding on one side moves a centered layer by half that amount.
// Positive x goes right and positive y goes down.
const place = (x, y) =>
  [Math.max(0, 2 * y), Math.max(0, -2 * x), Math.max(0, -2 * y), Math.max(0, 2 * x)].join(",");

// Clownfish face left. The tang faces right. Smaller, paler fish look farther away.
const fish = (name, width, x, y, motion, opacity = 1) => (
  <zstack padding={place(x, y)}>
    <image
      name={name}
      frame={width + "," + Math.round((width * 2) / 3)}
      mode="fit"
      animation={motion}
      opacity={opacity}
    />
  </zstack>
);

const bubbles = (x, y, distance) => (
  <zstack padding={place(x, y)}>
    <vstack spacing="6" animation={swing("vertical", 15, distance)} opacity={0.55}>
      <zstack padding="leading,5">
        <circle frame="3,3" color="#D4FFFF" stroke="0.7" />
      </zstack>
      <zstack>
        <circle frame="5,5" color="#D4FFFF" stroke="0.6" />
        <zstack padding={place(-1, -1)}>
          <circle frame="1.5,1.5" color="white" />
        </zstack>
      </zstack>
      <zstack padding="leading,3">
        <circle frame="2,2" color="#D4FFFF" />
      </zstack>
    </vstack>
  </zstack>
);

// The Lock Screen has room for a single still fish.
if (family === "accessoryInline") {
  $render(<text>Aquarium 🐠</text>);
} else if (family === "accessoryCircular") {
  $render(<image name="clownfish" mode="fit" frame="max" />);
} else if (family === "accessoryRectangular") {
  $render(
    <hstack spacing="6">
      <image name="clownfish" frame="44,30" mode="fit" />
      <text font="headline">Aquarium</text>
    </hstack>,
  );
} else {
  const small = family === "small";
  const shallow = small || family === "medium";
  const wide = family === "extraLarge";
  const tall = family === "extraLargePortrait";
  // Each lane has a different speed. A swing takes twice its duration to return.
  const spread = small ? 1 : wide ? 4 : 2;
  const depth = shallow ? 1 : tall ? 3.5 : 2;
  const size = small ? 38 : shallow ? 53 : wide || tall ? 86 : 74;
  $render(
    <zstack frame="max" background="#075883" clip="rect">
      <image name="reef" mode="fill" frame="max" clip="rect" />
      {bubbles(-49 * spread, -10 * depth, 29 * depth)}
      {!small && bubbles(53 * spread, 0, -33 * depth)}
      {fish(
        "tang",
        Math.round(size * 0.62),
        -25 * spread,
        -22 * depth,
        swing("horizontal", 30, 22 * spread),
        0.96,
      )}
      {!small &&
        fish(
          "tang",
          Math.round(size * 0.39),
          -45 * spread,
          -31 * depth,
          swing("horizontal", 30, 18 * spread),
          0.73,
        )}
      {!shallow &&
        fish(
          "tang",
          Math.round(size * 0.32),
          46 * spread,
          -16 * depth,
          swing("vertical", 30, 8 * depth),
          0.55,
        )}
      {fish("clownfish", size, 17 * spread, 5 * depth, swing("horizontal", 20, -29 * spread))}
      {fish(
        "clownfish",
        Math.round(size * 0.57),
        -21 * spread,
        25 * depth,
        swing("horizontal", 30, -23 * spread),
        0.92,
      )}
    </zstack>,
  );
}
