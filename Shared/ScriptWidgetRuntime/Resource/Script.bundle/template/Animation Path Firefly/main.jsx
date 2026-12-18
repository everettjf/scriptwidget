// Experimental Apple path animation. Other platforms may show a still image.
// Each leg takes one second. The final leg returns to the first point automatically.
const flight = $animation({
  type: "path",
  duration: 7,
  points: [
    [-40, 12],
    [-32, -23],
    [5, -34],
    [38, -12],
    [18, 4],
    [27, 35],
    [-17, 30],
  ],
});
$render(
  <zstack frame="max" background="#10291e">
    <circle frame="104,104" color="#183c2c" />
    <circle frame="68,68" color="#205239" />
    <zstack frame="28,28" animation={flight}>
      <circle frame="28,28" color="#e3ff66" opacity={0.2} />
      <circle frame="16,16" color="#e3ff66" opacity={0.5} />
      <circle frame="8,8" color="#ffffcb" />
    </zstack>
  </zstack>,
);
