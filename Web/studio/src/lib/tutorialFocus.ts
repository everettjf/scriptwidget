// Moving keyboard focus to the lesson heading when a lesson starts.
//
// Starting a lesson can create a project first, and the guide for the new
// lesson renders only after that. A single focus attempt on the next frame can
// find no heading, or the previous lesson's heading, and then focus is lost.
// So the request is kept until the guide of that lesson is on screen.

let pending: string | null = null;

/** Asks for the heading of `lessonId` to be focused as soon as its guide shows. */
export function requestTutorialHeadingFocus(lessonId: string) {
  pending = lessonId;
  focusTutorialHeadingIfReady();
}

/** Focuses the heading when the guide on screen is the requested lesson. */
export function focusTutorialHeadingIfReady() {
  if (pending === null) return;
  const guide = document.getElementById("tutorial-guide");
  const heading = document.getElementById("tutorial-heading");
  if (guide?.dataset.lessonId !== pending || !heading) return;
  heading.focus();
  if (document.activeElement === heading) pending = null;
}
