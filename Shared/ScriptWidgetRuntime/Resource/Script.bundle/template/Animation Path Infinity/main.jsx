// Experimental Apple path animation. Other platforms may show a still image.
// Sample a figure eight. Increase duration to slow down the bead.
const points = Array.from({ length: 5 }, (_, i) => {
  const t = (2 * Math.PI * i) / 5;
  return [Math.round(46 * Math.sin(t)), Math.round(22 * Math.sin(2 * t))];
});
$render(
  <zstack frame="max" background="#042d32">
    <circle frame="112,112" color="#196169" stroke="1" />
    <text font="108" color="#32858b">
      ∞
    </text>
    <circle
      frame="13,13"
      color="#fded86"
      animation={$animation({ type: "path", duration: 6, points })}
    />
  </zstack>,
);
