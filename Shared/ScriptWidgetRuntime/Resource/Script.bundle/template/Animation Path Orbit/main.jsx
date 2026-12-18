// Experimental Apple path animation. Other platforms may show a still image.
// Three equally spaced positions describe a circle. The moon keeps its orientation.
const orbit = $animation({
  type: "path",
  duration: 12,
  points: [
    [0, -46],
    [39.837, 23],
    [-39.837, 23],
  ],
});
$render(
  <zstack frame="max" background="#11132c">
    <circle frame="92,92" color="#555388" stroke="1" />
    <circle frame="52,52" color="#9080ff" />
    <circle frame="34,34" color="#c8bdff" />
    <text font="title2" animation={orbit}>
      🌙
    </text>
  </zstack>,
);
