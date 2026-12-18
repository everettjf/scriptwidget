# Looping paths on Apple widgets

Choose **Animation Path Orbit**, **Animation Path Infinity** or **Animation Path Firefly** in Templates. The examples work offline. Test the motion in the Apple app preview first. Web, Android, Windows and Linux do not implement this path effect.

These fixed-date iOS simulator snapshots show one pose per example.

| Orbit · 3 samples | Infinity · 5 samples | Firefly · 7 samples |
| --- | --- | --- |
| ![Moon orbiting a violet planet](images/path-Orbit.png) | ![Yellow bead on a figure eight](images/path-Infinity.png) | ![Firefly with a soft glow](images/path-Firefly.png) |

```jsx
const route = $animation({
  type: "path",
  duration: 6,
  points: [[0, -30], [26, 15], [-26, 15]],
});
$render(
  <zstack frame="max" background="#11132c">
    <text animation={route} color="#ffffff">Hello</text>
  </zstack>,
);
```

Each pair is an offset from the element's original center, in points. Positive x goes right and positive y goes down. The example takes two seconds to travel between samples, including the return to the start. The label stays upright. Reverse the order to reverse the motion. The clock is shared across views and starts at the Foundation reference date in UTC, so opening the preview can land anywhere on the loop.

- Supply exactly 3, 5 or 7 pairs of finite numbers in the range −256 to 256 and a full duration of 2 to 3,600 seconds. Invalid path parameters leave the view in place. Existing malformed JSON handling still applies.
- Keep some margin around the path. Smooth periodic interpolation can overshoot the supplied points. There are no individual timestamps, stops or Bézier handles.
- Reduce Motion and reduced luminance select the first point. A fixed preview date selects the corresponding pose. A missing system effect falls back to SwiftUI, which can stay still on the Home Screen. Use motion only for decoration.

## What the archive experiment establishes

[Kyle Ye's demonstration](https://x.com/KyleSwifter/status/2133230153170047183) describes emitting a SwiftUI display list into a system timeline archive and letting SpringBoard play the effects. The [follow-up](https://x.com/KyleSwifter/status/2133234483377864707) describes a possible Swift package. The claimed frame rate and App Review outcome have not been verified here.

Two details can be checked independently in OpenSwiftUI at revision `28e7d63`. [ArchiveData.swift](https://github.com/OpenSwiftUIProject/OpenSwiftUI/blob/28e7d6313b5c9795cf72c2081a740e491710f192/Sources/OpenSwiftUICore/View/Archive/ArchiveData.swift) uses the reported `0xD1561A71` magic value and handles attachments. [RepeatAnimation.swift](https://github.com/OpenSwiftUIProject/OpenSwiftUI/blob/28e7d6313b5c9795cf72c2081a740e491710f192/Sources/OpenSwiftUICore/Animation/Animation/RepeatAnimation.swift) represents infinite repetition with a nil repeat count. These matches support the description of the format. Neither demonstrates playback through WidgetKit.

There are three separate integration questions.

1. **Can we describe the view?** ScriptWidget already evaluates JSX into a bounded element tree. [OpenSwiftUI's archive host](https://github.com/OpenSwiftUIProject/OpenSwiftUI/blob/28e7d6313b5c9795cf72c2081a740e491710f192/Sources/OpenSwiftUICore/View/Archive/ArchivedViewHost.swift) has support for attachments, identity and encoding delegates. An encoder would also need to preserve layout, text metrics, image resources, accessibility and interaction regions for each widget family.
2. **Can we deliver it?** The [iOS provider](../iOS/ScriptWidgetWidget/ScriptWidgetTimelineProvider.swift) returns entries and a reload policy through [AppIntentTimelineProvider](https://developer.apple.com/documentation/widgetkit/appintenttimelineprovider). The iOS 27.2 SDK interface reviewed here exposes no documented input for a prebuilt `.chrono-timeline` payload. The effect identifiers in the post alone do not define the archive or its delivery. [Apple's data update animations](https://developer.apple.com/documentation/widgetkit/animating-data-updates-in-widgets-and-live-activities) last at most two seconds.
3. **Can we ship it?** [App Review guideline 2.5.1](https://developer.apple.com/app-store/review/guidelines/#software-requirements) requires public APIs. The absence of private linked symbols provides no assurance of approval. This prototype retains the project's existing undocumented clock-hand dependency in widget extensions. It adds no archive reader, writer, downloaded display lists or new private symbol lookup.

## Implementation and limits

The native modifier computes a discrete Fourier transform of the complex samples x + iy once per modifier construction. With an odd sample count N, the signed frequencies from −(N−1)/2 to +(N−1)/2 interpolate every waypoint. The zero term is a static translation. Each remaining coefficient is a 2D offset rotated at its signed frequency. Adjacent nested rotations use frequency differences, with a final counter-rotation on the payload. At most seven rotations wrap one copy of the view. Any failed rotation discards the whole chain. The timeline schedule and JavaScript execution frequency stay unchanged.

This covers periodic translation. It cannot animate opacity or scale independently, simulate a liquid surface, refract the wallpaper or animate perspective. The app preview samples the same formula using the existing SwiftUI scheduler at up to 30 updates per second. The actual extension depends on how WidgetKit applies signed periods, anchors and phase on each OS.

## Verification

`PublicAnimationTests` checks the sample positions across negative and positive time, input limits, a cycle boundary, reduced motion, reduced luminance and rendered pixel centroids. It substitutes public rotations at known angles to test the nested composition independently of the private effect. The native template tests exercise the JSX, and the browser parity fixture checks the element tree only.

Before shipping, install all three widgets next to static controls on a signed iPhone and Mac. Capture two full loops, compare orientation and timing across a timeline refresh, check reduced motion and dimming, and measure extension memory and power against the controls. Repeat after an OS update. No refresh-rate, power or installed-widget guarantee follows from a simulator snapshot.
