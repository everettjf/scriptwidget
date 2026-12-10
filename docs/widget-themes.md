# Widget themes

Open **Theme** above the editor on iOS, macOS or Web Studio. Start with **Layout Starter**, then choose **Connect layout to Meadow theme**. This explicit operation connects the literal root background, corner and padding; supported stack spacing; and literal text/icon styling. Font design is connected on each text element, where the native runtime applies it. Existing dynamic properties remain unchanged. Opening the panel alone never changes source.

Choose Meadow, Paper, Peach or Midnight, or edit individual tokens. Changes use the existing save/preview pipeline and each operation is one Undo step. Theme JSON in the panel can be copied into another widget's Theme panel and imported. The widget itself exports as an ordinary Package 2.0 archive containing JavaScript and its resources.

## Source convention

There is no new runtime API, permission or package manifest key. The editor recognizes one top-level literal `const widgetTheme` declaration:

```jsx
const widgetTheme = {
  background: "#F2FAF5",
  surface: "#FFFFFF",
  foreground: "#193F31",
  muted: "#607C70",
  accent: "#328963",
  titleFont: "headline",
  bodyFont: "caption",
  fontDesign: "rounded",
  corner: 20,
  padding: 16,
  spacing: 10
};
$render(
  <vstack background={widgetTheme.background} padding={widgetTheme.padding}
    spacing={widgetTheme.spacing} corner={widgetTheme.corner}>
    <text font={widgetTheme.titleFont} color={widgetTheme.foreground} fontDesign={widgetTheme.fontDesign}>Hello</text>
    <text font={widgetTheme.bodyFont} color={widgetTheme.muted} fontDesign={widgetTheme.fontDesign}>Make it yours.</text>
  </vstack>
);
```

All eleven tokens must be present. Colors are six or eight digit hex strings. Fonts and font design use the existing editor/native enum values. Corner and padding range from 0–48; spacing from 0–32. The surface token is available for manually connected nested cards; initialization does not replace every nested background. Only connected properties change when a preset is applied. New layers added with Layout remain literal until connected in Code.

The Theme panel changes declaration value ranges without regenerating the file. Layout shows the resulting token references as dynamic values; edit those values in Theme. Declaration comments, unrelated logic, text, imports and resources stay intact. Directives such as `"use strict"` retain their position before the initialized declaration.

Computed values, spreads, getters, missing/extra/duplicate tokens, mutable or aliased theme references, shadowing bindings, escaped identifiers and unsupported syntax disable Theme editing and preserve Code. Literal token reads use `widgetTheme.accent`, rather than computed access. Automatic initialization requires one direct top-level JSX render and no existing widgetTheme binding/reference. This is a deliberately supported source convention, not a proof of arbitrary JavaScript behavior. Read-only documents and stale edits cannot write through the panel.

## Reusable JSON

Theme JSON version 1 contains exactly `formatVersion`, `name` and `tokens`; tokens use the eleven fields above. The name is nonempty, at most 64 UTF-8 bytes and has no control characters. Input is limited to 4 KiB. Unknown keys, unsupported versions or invalid values are rejected before changing source. JSON contains presentation values only and does not load scripts or remote resources.

The shared Theme controls and browser preview after a Midnight preset and accent/padding edits:

![Theme controls with persisted source and preview](images/theme-web-studio.png)

The shared [Assets panel](studio-assets.md) inserts package images and original theme-aware shapes. Additional visual effects and final delivery checks remain tracked in the [capabilities plan](widget-capabilities-plan.md).

## Liquid Capsule style

The ready-made widgets in the Gallery share one look, built in the **Liquid Capsule** template: a dark panel, a capsule in the middle and a liquid level inside it with a wavy top, with a large number on the liquid. It uses only stacks, rectangles, ellipses, `clip="capsule"` and `$gradient`, so it needs no permission and every system draws it.

![Liquid Capsule on iPhone, Web Studio, Android, Windows and Linux](images/liquid-capsule-platforms.png)

How it is put together:

- **Panel**: a linear `$gradient` from `#1D4450` (top leading) to `#0E1C22` (bottom trailing) on the root `zstack` with `frame="max"`.
- **Rim and capsule**: a `zstack` 8 points larger than the capsule with the rim color `#2B4650`, holding the capsule `zstack` in `#0B1A20`. Both use `clip="capsule"`.
- **Capsule sizes**: small 128 × 64, medium 240 × 72, large 260 × 120 points; the crest height is 10, 12 and 16.
- **Liquid**: two layers, each a column with a `<spacer/>` on top so its content sits at the bottom. The front layer is the level color up to the level; the back layer is a lighter color a little higher and shifted by half a bump, which gives the surface depth.
- **Crest**: a row of ellipses, each 2.4 times as wide as the crest height, with a spacing of -0.4 times the crest height, centered on the top edge of the liquid. A rectangle of the same color covers the lower half of each bump.
- **Number**: a bold rounded `title` with a small `caption` unit beside it, in an `hstack` aligned to the bottom with the unit raised by `padding="bottom,5"`; a `caption2` label under it. Text is 18 points in from the leading edge.

Use the template's `style` object and change only the colors for another meaning, for example green for a charged battery or blue for memory. Keep the text dark on light liquid and light on dark liquid.

When the level changes, the number can sit across the edge of the liquid, half on the liquid and half on the empty capsule, where neither dark nor light text reads well. The ready-made widgets (Battery Capsule, Countdown Capsule, Timer Capsule and Weather Capsule) therefore put the number and its label on a small chip: a `vstack` with `padding="6"`, `corner="10"` and the translucent background `#B30B1A20` (an ARGB color), with light text `#F4F1E8`, 12 points in from the leading edge. It reads at any level.

What differs by system: Android, Windows and Linux draw text in Inter, which is a little wider than the Apple system font. Accented and vibrant rendering modes on iPhone, iPad and Mac show the shapes in a single tint; the number stays readable because it is drawn on top.
