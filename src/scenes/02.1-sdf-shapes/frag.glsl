// * LEVEL 2.1 — MORE SDF SHAPES. A gallery: one panel per shape or trick.
//
// Level 2 built the machinery: a distance field, coverage for the edge, a
// glow, booleans, repetition, transforms. It only ever drew two shapes, a
// circle and a box. This level keeps all of that and asks the next question:
// how do you get a distance for ANY shape?
//
// Most of the answers are one of three moves, and the rows follow them:
//
//   row 1  change a distance you already have (round it, hollow it), or
//          build a new one from a line or a plane
//   row 2  fold space before measuring: mirrors, angles, polar repeats
//   row 3  exact shapes from Inigo Quilez's list, read line by line
//   row 4  when a field is NOT a true distance, and putting shapes to use
//
// Reference for row 3 and beyond: iquilezles.org/articles/distfunctions2d
// (every 2D SDF there comes with a live demo). The Book of Shaders chapter 7
// covers rows 1 and 2 more gently.
//
// * HOW THIS FILE IS ORGANISED
//
//        +----------------+----------------+----------------+----------------+
//        | 0  rounded box | 1  ring and    | 2  segment and | 3  half-plane  |
//        |                |    onion       |    capsule     |                |
//        +----------------+----------------+----------------+----------------+
//        | 4  mirror fold | 5  polygon     | 6  flower      | 7  polar       |
//        |                |    (polar)     |    (polar)     |    repeat      |
//        +----------------+----------------+----------------+----------------+
//        | 8  triangle    | 9  pie         | 10 heart       | 11 elongate    |
//        +----------------+----------------+----------------+----------------+
//        | 12 a fake      | 13 an icon     | 14 shape zoo   | 15 morph tour  |
//        |    distance    |    from parts  |    (per cell)  |                |
//        +----------------+----------------+----------------+----------------+
//
// Every panel starts empty (todoColor) and has its own comment right above
// its function: what it is about, the one new idea, and a question to
// predict before you run it. Hints with the actual code come one step at a
// time, like level 2's panels 13 to 15.
//
// The shared machinery is copied from level 2, trimmed to what every panel
// needs. Level 2's comments explain each piece in full; here they are short.
//
//    sdCircle / sdBox             the two shapes you already know
//    panelPos / panelOnePixel     where am I in this panel, how big is a pixel
//    coverage / glowFrom          the edge mask and the glow
//    paintShape / paintField      the two standard looks (see below)
//    finishPanel                  the border, last, same as every level
//
// Two looks, so each panel can choose:
//
//   paintShape(dist, onePixel)    the finished look: fill and glow, as in
//                                 level 2's panel 11
//   paintField(dist, onePixel)    the X-RAY: inside tinted, contour rings
//                                 every 1/CONTOUR_FREQ, and the edge drawn
//                                 as a line. Evenly spaced rings mean a true
//                                 distance; bunched or stretched rings mean
//                                 it is not (panels 6 and 12 are about that)
//
// Bring hash21, rotate2d or repeatDomain over from level 2 when a panel
// first needs them (panels 7 and 14); copying a helper the moment it earns
// its place is part of the exercise.

// * PALETTE
vec3 shapeColor   = vec3(0.0, 0.0, 0.0);
vec3 bgColor      = vec3(0.05, 0.04, 0.35);
vec3 insideColor  = vec3(0.55, 0.30, 0.12);   // paintField only: the inside, so the sign is visible
vec3 outlineColor = vec3(1.0, 1.0, 1.0);
vec3 borderColor  = vec3(0.35, 0.42, 0.62);   // the panel separator, same as every level
vec3 todoColor    = vec3(0.11, 0.10, 0.16);   // an empty panel waiting for its exercise

// * TUNING — the space of each constant is in its comment, as in level 2:
//
//   screen pixels   measured in onePixel, independent of zoom
//   pos units       -1..1 across the short axis of a PANEL
const float PI             = 3.14159265;
const float TWO_PI         = 6.28318531;
const float PANELS_ACROSS  = 4.0;              // count
const float PANELS_DOWN    = 4.0;              // count
const float BORDER_PIXELS  = 1.0;              // screen pixels: the panel separator
const float OUTLINE_PIXELS = 1.0;              // screen pixels (half the line width), paintField's edge
const float GLOW_PIXELS    = 6.0;              // screen pixels
const float GLOW_INTENSITY = 0.3;              // brightness, unitless
const float CONTOUR_FREQ   = 10.0;             // rings per pos unit
const float CONTOUR_AMOUNT = 0.25;             // brightness, unitless

// * THE TWO SHAPES FROM LEVEL 2. Level 2's sdBox comment walks through the
// fold, the overshoot, and the inside and outside halves.
float sdCircle(in vec2 pos, in float radius) {
  return length(pos) - radius;
}
float sdBox(in vec2 pos, in vec2 halfSize) {
  vec2 overshoot = abs(pos) - halfSize;
  return length(max(overshoot, 0.0)) + min(max(overshoot.x, overshoot.y), 0.0);
}

// * WHERE AM I, AND HOW BIG IS A PIXEL. pos runs -1..1 across the panel's
// short side with y up; onePixel is one screen pixel in those units.
vec2 panelPos(in vec2 tileUv, in vec2 tilePixel) {
  vec2 panelSize = 1.0 / tilePixel;                        // the panel, in screen pixels
  return (2.0 * tileUv - 1.0) * panelSize / min(panelSize.x, panelSize.y);
}
float panelOnePixel(in vec2 tilePixel) {
  vec2 panelSize = 1.0 / tilePixel;
  return 2.0 / min(panelSize.x, panelSize.y);
}

// * EDGE AND GLOW. coverage is 0 inside, 1 outside, one pixel of ramp;
// glowFrom is 1 at the edge and fades by a third every GLOW_PIXELS outside.
float coverage(in float dist, in float onePixel) {
  return clamp(0.5 + dist / onePixel, 0.0, 1.0);
}
float glowFrom(in float dist, in float onePixel) {
  float falloff = 1.0 / (GLOW_PIXELS * onePixel);
  return exp(-falloff * max(dist, 0.0));
}

// * THE TWO LOOKS. Both take a distance in pos units and nothing else, so
// any shape this level builds can be shown either way by swapping one call.
vec3 paintShape(in float dist, in float onePixel) {
  vec3 color = bgColor;
  color += glowFrom(dist, onePixel) * outlineColor * GLOW_INTENSITY;   // light first
  color  = mix(shapeColor, color, coverage(dist, onePixel));           // fill covers it
  return color;
}
vec3 paintField(in float dist, in float onePixel) {
  vec3 color = mix(insideColor, bgColor, step(0.0, dist));             // which side of the edge
  float rings = 0.5 + 0.5 * cos(dist * CONTOUR_FREQ * TWO_PI);         // 1 on each ring, 0 between
  color *= 1.0 - CONTOUR_AMOUNT * rings;                               // rings darken a little
  float edgeLine = coverage(abs(dist) - OUTLINE_PIXELS * onePixel, onePixel);
  return mix(outlineColor, color, edgeLine);                           // the edge, on top
}

// * BORDER, the same as levels 1.1, 1.2 and 2.
float panelBorder(in vec2 tileUv, in vec2 tilePixel) {
  vec2 toEdge = min(tileUv, 1.0 - tileUv) / tilePixel;   // in screen pixels
  float dist = min(toEdge.x, toEdge.y) - BORDER_PIXELS;
  return 1.0 - clamp(0.5 + dist, 0.0, 1.0);
}
vec3 finishPanel(in vec3 color, in vec2 tileUv, in vec2 tilePixel) {
  return mix(color, borderColor, panelBorder(tileUv, tilePixel));
}
vec3 todoPanel(in vec2 tileUv, in vec2 tilePixel) {
  return finishPanel(todoColor, tileUv, tilePixel);
}

// ===========================================================================
// ROW 1 — CHANGE A DISTANCE YOU HAVE, OR BUILD ONE FROM A LINE OR A PLANE
// ===========================================================================

// * PANEL 0 — ROUNDED BOX.
//
//   1. [done] a plain box, seen through paintField
//   2. [done] shrink it, then grow it back rounded
//
// The idea: subtracting a number from ANY distance grows the shape by that
// much, and growing a shape rounds its corners, because every point of the
// new edge is the same distance from the old one. A box grown by r has
// corners of radius r.
//
// The catch: it also gets bigger by r on every side. So shrink the box
// first, then grow it back: sdBox(pos, halfSize - r) - r keeps the same
// outer size with rounded corners.
//
// Show it with paintField first, then paintShape.
//
// Predict: with r as big as the box's shorter half-size, what shape is it?
//
// * STEP 1 — WHY THE OUTSIDE RINGS ARE ALREADY ROUND
//
// A ring is "every point this far from the box". Outside a FACE, the nearest
// part of the box is a point straight across on that face, so the ring runs
// parallel to it: a straight line. Outside a CORNER, the nearest part of the
// box is the corner point itself, and "everything this far from one point"
// is a circle. So each ring is four straight pieces joined by four quarter
// circles around the corners:
//
//         ,---------------------,      a ring at distance d
//        /  +-----------------+  \     straight beside each face,
//       |   |                 |   |    a quarter circle of radius d
//       |   |       box       |   |    round each corner
//       |   |                 |   |
//        \  +-----------------+  /
//         '---------------------'
//
// In sdBox that is the outside half, length(max(overshoot, 0.0)). Past one
// face only one component survives and length is just that number; past a
// corner both survive and length gives the straight-line distance to the
// corner point.
//
// INSIDE, the rings stay square, with sharp corners and a diagonal crease
// running into each corner. In there the nearest edge is whichever face is
// closer, max() picks it, and switching from one face to the other happens
// exactly on the diagonal.
//
// That outside ring at distance r IS a rounded box: the box grown by r,
// corners of radius r. Step 2 just draws that ring as the edge.
//
// * SIZES: halfSize IS HALF
//
// sdBox takes a HALF-size, the distance from the centre to each face. With
// vec2(0.8, 0.4) the box runs from -0.8 to 0.8 across, so its full width is
// 2 * 0.8 = 1.6 pos units, and its height is 0.8. In screen pixels that is
// 1.6 / onePixel.
//
// How wide is the panel itself, in pos units? pos runs -1..1 along the
// panel's SHORT side, and further along the long side, in proportion. The
// quick way to ask is panelPos of the far corner:
//
//     vec2 panelHalf = panelPos(vec2(1.0), tilePixel);   // the top-right corner
//
// On a landscape window the panels are landscape too, so panelHalf is about
// (1.78, 1.0) at 16:9. A box with halfSize = panelHalf fills the panel edge
// to edge; 0.8 across fills 0.8 / 1.78, a bit under half of it.
//
// The code uses panelHalf * 0.6: 60% of the panel in BOTH directions, so a
// border of 20% of the panel shows on every side (0.6 of the half-size is
// 60% of the full size, centred). The box copies the panel's proportions:
// about 1.07 by 0.6 at 16:9, and on a tall phone screen it turns into a
// TALL box. That is the trade against a fixed size like vec2(0.8, 0.4),
// which keeps its shape but may not fit.
//
// * STEP 2 — HOW SUBTRACTING ROUNDS THE CORNERS
//
// "dist - radius" changes every pixel's answer by the same amount, so the
// place where the answer is 0, the edge, moves to where the OLD answer was
// radius. That is step 1's ring at distance radius, and that ring already
// has round corners. Subtracting does not bend anything; it just picks a
// different ring to be the edge.
//
// Three pixels near the top-right corner of the SHRUNK box, radius 0.2:
//
//   pixel                          old dist   new dist (old - 0.2)
//   0.2 straight out from a face   0.20       0.00    on the new edge
//   0.2 out, diagonally from the   0.20       0.00    on the new edge too
//     corner point
//   (0.2, 0.2) past the corner,    0.28       0.08    OUTSIDE: the square
//     where a square grow would                         corner is cut off
//     put the new corner
//
// The first two are on the edge, the third is not, so the new edge runs
// round the corner on a circle of radius 0.2 instead of out to a point.
//
// Growing also makes the box bigger by radius on every side, which is why
// the box is SHRUNK by the same radius first, inside sdBox. Shrink, then
// grow: the flat faces end up where they started and only the corners
// change.
//
// The two predictions:
//
//   only the outside "- radius"   the box grows by radius all round:
//                                 rounded, but too big
//   radius = 0.6, the box's       the short sides become half circles:
//     shorter half-size           a pill (a stadium). Panel 2's capsule
//                                 is the same shape, built another way
//
// Keep radius at or below the smaller half-size. Past it, the shrunk box
// gets a NEGATIVE half-size on that axis, and sdBox was never written for
// that: the shape stops growing round and starts doing odd things.
//
// Swap paintField for paintShape to see it as a finished shape; the rings
// were only there to show why it works.
vec3 panelRoundedBox(in vec2 tileUv, in vec2 tilePixel) {
  vec2  pos       = panelPos(tileUv, tilePixel);
  vec2  panelHalf = panelPos(vec2(1.0), tilePixel);    // the top-right corner: the panel's half-size
  float onePixel  = panelOnePixel(tilePixel);
  float radius    = 0.2;                               // corner radius, pos units
  float dist      = sdBox(pos, panelHalf * 0.6 - radius) - radius;   // shrink by radius, then grow back round
  return finishPanel(paintField(dist, onePixel), tileUv, tilePixel);
}

// * PANEL 1 — RING AND ONION.
//
//   1. [done] a ring: abs() of a circle's distance, minus a thickness
//   2. [done] an onion: the same move again, on the ring
//
// The idea: abs(dist) - thickness turns any filled shape into a hollow
// shell of that thickness, centred on the old edge. (Level 2's outline used
// exactly this; here it becomes a shape of its own.) Do it to a circle and
// you get a ring. Do it again to the ring and you get two rings: an onion.
//
// Predict: abs() of the ring's distance, minus a thickness. How many edges
// does the result have, and why?
//
// * STEP 1 — abs() MAKES A SHELL
//
// abs() flips negative numbers to positive and leaves positive ones alone.
// Inside the circle the distance was negative, so abs() turns the inside
// into a mirror image of the outside: positive everywhere, and 0 only on
// the old edge. The circle stops being a filled disc and becomes a LINE, a
// shape with no thickness at all.
//
//   radius from the middle   0.3    0.5    0.6    0.7    0.9
//   circleDist              -0.3   -0.1    0.0    0.1    0.3
//   abs(circleDist)          0.3    0.1    0.0    0.1    0.3
//   minus 0.1                0.2    0.0   -0.1    0.0    0.2
//
// Then "- thickness" is panel 0's "subtract to grow", applied to that line:
// it grows by 0.1 on BOTH sides. So there are two edges, at radius 0.5 and
// 0.7, and the inside (the tinted band) is the ring between them, 0.2 wide,
// centred on the old edge. The rings in paintField now spread outward from
// both edges: inward toward the middle as well as out.
//
// This works on ANY distance, not just a circle: abs(sdBox(...)) - t is a
// hollow box, a picture frame. Level 2's outline (panel 10) was this same
// line; there it was painted as ink, here it is the shape itself.
//
// * STEP 2 — THE ONION: abs() AGAIN, ON THE RING
//
// The ring's distance has two edges, at radius 0.5 and 0.7. abs() turns
// each of them into a thin line, and "- thickness2" grows each line by 0.03
// on both sides. So the one thick ring becomes TWO thin rings, centred on
// the old edges:
//
//   thin ring around 0.5    edges at 0.47 and 0.53
//   thin ring around 0.7    edges at 0.67 and 0.73
//
// Count rings, not edges, and the pattern is plain: every abs() doubles them.
//
//   abs() applied    0      1      2      3
//   rings            disc   1      2      4
//   white edges      1      2      4      8
//
// thickness2 has to stay under the GAP between the two edges it is growing
// around, or neighbours meet. Here the thin rings' centres are 0.2 apart, so
// at thickness2 = 0.1 they touch in the middle and merge back into one.
//
// * THREE RINGS? abs() CANNOT DO IT
//
// abs() only ever doubles, so 1, 2, 4, 8 and nothing between. To get an odd
// count, ADD a ring with a union, level 2's min():
//
//   float middleRing = abs(circleDist) - thickness2;   // a thin ring at 0.6
//   dist = min(dist, middleRing);                      // the onion's 2, plus 1
//
// min keeps whichever shape is nearer, so all three show and the field
// stays a distance. The same works for any count: build each ring from
// abs(sdCircle(pos, r)) - t at its own radius and min them together.
// For MANY evenly spaced rings there is a better tool, repeating the radius
// the way level 2 repeated the grid; panel 7's polar repeat is its cousin.
vec3 panelRingOnion(in vec2 tileUv, in vec2 tilePixel) {
  vec2  pos        = panelPos(tileUv, tilePixel);
  float onePixel   = panelOnePixel(tilePixel);
  float circleDist = sdCircle(pos, 0.6);
  float thickness  = 0.1;                           // half the ring's width, pos units
  float ringDist   = abs(circleDist) - thickness;   // step 1: one ring, edges at 0.5 and 0.7
  float thickness2 = 0.03;                          // half each thin ring's width
  float dist       = abs(ringDist) - thickness2;    // step 2: each edge becomes a thin ring
  return finishPanel(paintField(dist, onePixel), tileUv, tilePixel);
}

// * PANEL 2 — SEGMENT AND CAPSULE.
//
//   1. [done] the distance to an endless line through a and b
//   2. [done] clamp it, so it stops at a and b: a segment
//   3. [done] subtract a radius: a capsule
//
// The idea: the distance to a line SEGMENT from a to b. Find the nearest
// point on it, using dot() to project onto the line and clamp() to stop at
// the two ends, then measure to that point. Subtract a radius and the line
// becomes a capsule (a pill), panel 0's trick again.
//
// New tool: dot(). It measures how far one vector goes along another.
//
// Predict: the clamp stops the nearest point at the ends. Without it, what
// would the shape be?
//
// * STEP 1 — THE DISTANCE TO A LINE, ONE PIECE AT A TIME
//
// Start with the easy case: a = (0, 0) and b = (1, 0), the x axis. Then
// pa = pos, ba = (1, 0), and the four lines become:
//
//   dot(pa, ba) / dot(ba, ba)  = pos.x / 1        h is just pos.x
//   ba * h                     = (pos.x, 0)       straight down onto the axis
//   pa - ba * h                = (0, pos.y)       the gap: straight up
//   length(...)                = abs(pos.y)       height above the axis
//
// The distance to a flat line is how far above or below it you are. The
// four lines do exactly that, for a line pointing ANY way.
//
// dot() is what makes "any way" work. Think of the line as the ground and
// shine a light straight down onto it: dot(pa, ba) / dot(ba, ba) is where
// the SHADOW of this pixel lands, as a fraction of the trip from a to b.
//
//   h = 0     the shadow is on a
//   h = 1     the shadow is on b
//   h = 0.5   halfway between
//   h > 1     past b;   h < 0   before a
//
// ba * h turns that fraction back into a position along the line (measured
// from a), and pa - ba * h is the arrow from that shadow up to the pixel.
// Its length is the distance.
//
// Worked through for the real a = (-0.6, -0.3), b = (0.6, 0.3) and the
// pixel at (0, 0.5):
//
//   pa = pos - a          = (0.6, 0.8)
//   ba = b - a            = (1.2, 0.6)
//   dot(pa, ba)           = 0.6 * 1.2 + 0.8 * 0.6 = 1.2
//   dot(ba, ba)           = 1.2 * 1.2 + 0.6 * 0.6 = 1.8
//   h                     = 1.2 / 1.8 = 0.67      two thirds of the way to b
//   ba * h                = (0.8, 0.4)            so the shadow is at a + that,
//                                                  (0.2, 0.1), on the line
//   pa - ba * h           = (-0.2, 0.4)           shadow to pixel
//   dist = length(...)    = 0.45
//
// What it draws, which answers the three predictions:
//
//   h at a, at b, past b   0, 1, and above 1: the pixel at b + (b - a) * 0.5,
//                          (1.2, 0.6), gets h = 1.5
//   does it stop at a, b   no. Nothing limits h, so the shadow can land
//                          anywhere on the endless line, and the white line
//                          runs right across the panel
//   the inside             there is none. dist is a length, never negative,
//                          so paintField has nothing to tint: just the
//                          zero-width line drawn as its edge, and straight
//                          rings parallel to it on both sides
//
// Step 2 limits h to 0..1 with clamp(), which is what turns the endless
// line into a segment with round ends.
//
// * STEP 2 — clamp() STOPS THE SHADOW AT THE ENDS
//
//   shadow = dot(pa, ba) / dot(ba, ba)    where the shadow WOULD land
//   h      = clamp(shadow, 0.0, 1.0)      where it is allowed to land
//
// Between a and b nothing changes: shadow is already 0..1, clamp leaves it
// alone, and the distance is still "straight up from the line". Past b the
// shadow wants to keep going, clamp holds it at 1, so ba * h is b itself and
// dist becomes the distance to the single point b. The same at a with 0.
//
// So the white line now stops at a and b, and the rings change shape:
// straight and parallel beside the segment, HALF CIRCLES round each end,
// because "everything this far from one point" is a circle. The same reason
// panel 0's box had round rings outside its corners. Every ring is a
// stadium (a running-track shape).
//
// The pixel from step 1, (1.2, 0.6), half a trip past b:
//
//                  shadow   h     nearest point    dist
//   step 1         1.5      1.5   (1.2, 0.6)       0      on the endless line
//   step 2         1.5      1.0   b = (0.6, 0.3)   0.67   length(pos - b)
//
// It was ON the line before; now the line ends at b, 0.67 away.
//
// * STEP 3 — A CAPSULE: SUBTRACT A RADIUS
//
// Panel 0's "subtract to grow" once more. The segment has no thickness;
// "- radius" moves the edge out to step 2's ring at that distance, which is
// straight along the sides and a half circle round each end. A pill.
//
// The three predictions:
//
//   the inside      it appears. dist was a length, never below 0, so
//                   paintField had nothing to tint. Now it is negative within
//                   radius of the segment, that band is tinted, and the white
//                   edge moves out to the outline. The tint IS "where dist is
//                   negative", so seeing it is seeing a solid shape
//   tip to tip      1.34 + 2 * 0.15 = 1.64. The segment is sqrt(1.8), about
//                   1.34, and each round end sticks out one radius past its
//                   endpoint
//   vs panel 0      both are exact distances, so glows and outlines behave
//                   the same on either. They differ in what you describe:
//
//                     rounded box     centre, half-sizes, corner radius;
//                                     always lined up with the axes (tilting
//                                     needs rotate2d); a pill only at the
//                                     largest radius
//                     capsule         two endpoints and a radius; any angle
//                                     for free, just move a or b; always a
//                                     pill
//
// So a capsule is the shape for anything that goes from one point to
// another: a stroke, a limb, a clock hand. Move b with iTime and it sweeps.
vec3 panelSegment(in vec2 tileUv, in vec2 tilePixel) {
  vec2  pos      = panelPos(tileUv, tilePixel);
  float onePixel = panelOnePixel(tilePixel);

  vec2  a      = vec2(-0.6, -0.3);            // the two points
  vec2  b      = vec2( 0.6,  0.3);
  vec2  pa     = pos - a;                     // from a to this pixel
  vec2  ba     = b - a;                       // from a to b
  float shadow = dot(pa, ba) / dot(ba, ba);   // where the pixel's shadow lands: 0 at a, 1 at b
  float h      = clamp(shadow, 0.0, 1.0);     // ...but not past either end
  float radius = 0.15;                        // the capsule's half-thickness, pos units
  float dist   = length(pa - ba * h) - radius;   // distance to the segment, grown by radius: a capsule
  return finishPanel(paintField(dist, onePixel), tileUv, tilePixel);
}

// * PANEL 3 — HALF-PLANE.
//
//   1. [done] a half-plane on its own
//   2. [done] cut a circle with it, using max
//   3. [done] turn it over time, so the cut sweeps
//
// The idea: the simplest SDF there is. dot(pos, normal) - offset is the
// distance to a straight, endless edge; normal is a length-1 vec2 that
// points to the outside. Everything on one side is inside.
//
// Then cut with it: max() with level 2's circle (intersection) slices the
// circle along that line. Turn the normal over time and the cut sweeps.
//
// Predict: what happens if normal is NOT length 1, say twice as long?
// (Look at the contour rings.)
//
// * STEP 1 — dot() WITH A LENGTH-1 NORMAL IS A DISTANCE
//
// normal is a direction: the way OUT of the shape. dot(pos, normal) is how
// far pos reaches in that direction, panel 2's shadow again, but with no
// dividing, because normal has length 1. With normal = (0, 1) it is just
// pos.y: a flat edge along the x axis, inside below.
//
// The edge is where dot(pos, normal) = 0, which is the straight line through
// the middle at right angles to normal. Positive on the side normal points
// to (outside), negative on the other (inside, tinted). Every contour ring
// is a straight line parallel to the edge, 0.1 apart.
//
// * WHAT normalize(vec2(1.0, 1.0)) GIVES, AND WHY
//
// normalize keeps a vector's direction and makes its length 1, by dividing
// it by its own length:
//
//   length(vec2(1, 1))     = sqrt(1*1 + 1*1) = sqrt(2) = 1.414
//   vec2(1, 1) / 1.414     = (0.707, 0.707)
//
// So the normal is (0.707, 0.707): the same 45-degree direction, up and to
// the right, but one unit long. The edge is the diagonal through the middle
// from top-left to bottom-right, the outside is up-right, and the tinted
// inside is down-left.
//
// Why bother? Without it, dot(pos, vec2(1, 1)) is pos.x + pos.y, which is
// sqrt(2) times too big: a pixel 0.1 from the edge would be told 0.141. The
// edge stays in the same place (0 times anything is 0), so the fill looks
// fine, but the contour rings squeeze to 0.071 apart and an outline comes
// out 1.4 times thinner than asked. Only a length-1 normal gives a TRUE
// distance. (This is also the answer to the "twice as long" prediction
// above: everything twice too big, rings twice as close.)
//
// offset is left out here, so it is 0 and the edge passes through the
// middle. "- offset" slides it out along normal, panel 0's subtract to grow.
//
// * STEP 2 — CUT A CIRCLE: max() IS "INSIDE BOTH"
//
// max(circleDist, planeDist) is level 2's intersection: the result is
// negative only where BOTH are negative, so what is left is the part of the
// circle that is also on the half-plane's inside. Because the plane is a
// true distance, the cut is a clean straight edge, and the field stays a
// distance (exact inside, a close bound outside near the two corners).
//
// The three predictions:
//
//   which half is left   DOWN-LEFT, not up-right. The half-plane's inside
//                        is the negative side, which is the side normal
//                        points AWAY from. normal points up-right, so up-
//                        right is outside the plane and gets cut off
//   max(circleDist,      the other half, up-right. Negating flips which
//     -planeDist)        side of the plane counts as inside, so the cut
//                        keeps the opposite piece. That is level 2's
//                        subtraction, max(a, -b), panels 6 and 7: here it
//                        reads "circle minus the half-plane"
//   offset 0.3           bigger than half. "- offset" moves the plane's
//                        edge 0.3 OUT along normal, so its inside grows and
//                        less of the circle is cut away. With radius 0.6,
//                        the cut is halfway out from the middle to the rim,
//                        and about 80% of the disc stays: a cap is shaved
//                        off rather than a half
//
// Turning normal is how you choose WHERE to cut; offset is how DEEP.
//
// * STEP 3 — THE CUT SWEEPS
//
//   normal = vec2(cos(iTime), sin(iTime))
//
// The same pair as level 2's orbit: a point going round a circle of radius
// 1, read here as a DIRECTION going round. The plane turns with it, and so
// does the half disc it leaves.
//
// The three predictions:
//
//   no normalize   cos and sin each staying in -1..1 is not quite the
//                  reason: (0.6, 0.6) has both parts in range but length
//                  0.85. The reason is that cos(t)^2 + sin(t)^2 = 1 for
//                  EVERY t, so length(vec2(cos t, sin t)) is always exactly
//                  1. Any point made from cos and sin of one angle is on
//                  the unit circle, already normalised
//   direction      anticlockwise: (1, 0) at the start, (0, 1) a quarter
//                  turn later, right to top with y up, the same as level 2
//   at iTime = 0   the LEFT half. normal = (1, 0) points right, the right
//                  side is outside the plane and is cut away
//
// So the kept half is always the side opposite normal, and it turns round
// at one radian per second, a full turn in about 6.3 seconds.
vec3 panelHalfPlane(in vec2 tileUv, in vec2 tilePixel) {
  vec2  pos        = panelPos(tileUv, tilePixel);
  float onePixel   = panelOnePixel(tilePixel);

  vec2  normal     = vec2(cos(iTime), sin(iTime));  // turns anticlockwise; always length 1, pointing OUT
  float planeDist  = dot(pos, normal);             // how far along normal; the edge passes through the middle
  float circleDist = sdCircle(pos, 0.6);
  float dist       = max(circleDist, planeDist);   // inside only where BOTH are inside: a half disc
  return finishPanel(paintField(dist, onePixel), tileUv, tilePixel);
}

// ===========================================================================
// ROW 2 — FOLD SPACE BEFORE MEASURING
// ===========================================================================

// * PANEL 4 — MIRROR FOLD.
//
//   1. [done] fold x: one circle becomes two
//   2. [done] fold y as well: two become four
//   3. [done] a shape that crosses the fold line
//
// The idea: pos.x = abs(pos.x) folds the left half of the panel onto the
// right. Draw ONE shape on the right and you get its mirror image on the
// left for free. sdBox already does this inside itself; this panel does it
// by hand, on purpose.
//
// Fold y as well and one shape becomes four.
//
// Predict: a circle placed exactly ON the fold line (x = 0). What does the
// fold do to it?
//
// * STEP 1 — FOLD x: abs() IS A MIRROR
//
// p.x = abs(p.x) turns x = -0.5 into 0.5. So a pixel on the left asks
// EXACTLY the same question as its mirror pixel on the right, and gets the
// same answer. Draw one circle at (0.5, 0.2) and the left half of the panel
// shows it again at (-0.5, 0.2), a mirror image, without drawing it twice.
//
// The fold changes the QUESTION, not the shape: sdCircle still only knows
// one circle. Every pixel is folded into the right half before it asks.
//
// The rings, and the crease along x = 0: near the middle, a pixel is the
// same distance from both circles, and the rings from the two sides meet
// in sharp points down the centre line. That is not a fault. It is exactly
// what level 2's union, min() of two separate circles, would draw: the
// fold IS a union of the shape and its mirror image, done for the price of
// one. It stays a true distance as long as the shape does not cross the
// fold line; step 3 shows what happens when it does.
//
// * STEP 2 — FOLD y TOO: ONE QUARTER DOES ALL THE WORK
//
// p.y = abs(p.y) mirrors top and bottom the same way. After both folds every
// pixel, wherever it is, asks its question in the TOP-RIGHT quarter, so the
// one circle at (0.5, 0.2) shows four times:
//
//     (-0.5,  0.2)     ( 0.5,  0.2)    <- the one actually drawn
//     (-0.5, -0.2)     ( 0.5, -0.2)
//
// A word on naming, since it trips everyone up: abs(p.x) flips left and
// right, which is a mirror ACROSS the y axis (the vertical line x = 0);
// abs(p.y) flips top and bottom, a mirror across the x axis. The axis named
// is the one that stays put.
//
// The two lines are the same as one, p = abs(p), because abs works on each
// part of a vec2 separately.
//
// That is exactly why sdBox starts with abs(pos). A box centred on the
// middle is symmetric both ways, so all four corners are the same problem.
// The fold sends every pixel to the top-right quarter, and the rest of
// sdBox only ever works out ONE corner and two faces. Folding first turns
// four cases into one; it is the first trick to reach for whenever a shape
// is symmetric.
//
// * STEP 3 — WHEN THE SHAPE CROSSES THE FOLD
//
// a. Centred ON the fold, at (0.0, 0.2). The fold shows the right half of
//    the circle on both sides, and since a circle centred on x = 0 is its
//    own mirror image, the result looks like ONE circle, as if the x fold
//    were not there. (The y fold still makes a second one at (0.0, -0.2).)
//    That answers this panel's first question: a shape that is already
//    symmetric across the fold line gets nothing new from it.
//
// b. Overlapping it, at (0.15, 0.2), radius 0.25. The circle reaches 0.1
//    past x = 0, into its own mirror image, and the two merge into one blob
//    with a pinched waist. The y fold does the same top and bottom (0.2 is
//    less than the radius 0.25), so all four copies join: a butterfly.
//
// And yes, a crease INSIDE, along x = 0 and y = 0. Every pixel only ever
// measures to the ONE copy in its own quarter, and the answer switches to
// the next copy right at the fold, so the rings kink there instead of
// running smoothly across.
//
// That is the same as level 2's min() union of overlapping shapes, and it
// has the same catch. OUTSIDE, the distance is still exact. INSIDE, where
// the copies overlap, it is only a bound: the real distance to the
// butterfly's edge can be larger than what one copy reports, because that
// copy's edge is buried inside the other copy. Fine for the fill and for an
// outer glow; it would matter only for something that reads the inside,
// like an inner outline.
//
// So the rule for a clean fold: keep the shape on its own side of the
// line, or accept the crease where it crosses.
vec3 panelMirrorFold(in vec2 tileUv, in vec2 tilePixel) {
  vec2  pos      = panelPos(tileUv, tilePixel);
  float onePixel = panelOnePixel(tilePixel);

  vec2  p        = pos;
        p.x      = abs(p.x);                           // FOLD: the left half now asks the right half's question
        p.y      = abs(p.y);                           // FOLD again: the bottom half asks the top half's
  float dist     = sdCircle(p - vec2(0.15, 0.2), 0.25); // one circle, reaching 0.1 past the fold: a butterfly
  return finishPanel(paintField(dist, onePixel), tileUv, tilePixel);
}

// * PANEL 5 — REGULAR POLYGON, THE POLAR WAY (Book of Shaders chapter 7).
//
//   1. [done] split the panel into N wedges, shown as greys
//   2. [done] measure against each wedge's flat edge: the polygon
//   3. [done] try different N, and see where it is not a true distance
//
// The idea: turn pos into an angle and a radius (atan and length, as in
// level 1.2's colour wheel). Split the full turn into N equal slices, find
// which slice this pixel is in, and measure against that slice's flat edge.
// One formula, any number of sides.
//
// Show it with paintField: inside it behaves like a distance, but outside the
// corners the rings come out pointed instead of round, which is the giveaway
// that it is only close to a distance there.
//
// Predict: N = 3, 4, 6, then 50. What does 50 look like?
//
// * STEP 1 — WHICH WEDGE AM I IN
//
// The same move as level 2's cellId, but counting slices of a turn instead
// of grid cells:
//
//   angle    = atan(...)                    which direction this pixel is in
//   slice    = TWO_PI / N                   one wedge's angle: 72 degrees at N = 5
//   sliceId  = floor(angle / slice + 0.5)   which wedge, counted from the 0 direction
//   mod(sliceId, N)                         0 .. N-1, folding the negative ids
//
// Two things in the code to notice.
//
// atan(pos.y, pos.x), y FIRST, the same as level 1.2's colour wheel. The
// order of the two arguments picks where 0 is and which way angles grow:
//
//   atan(y, x)   0 points RIGHT, angles grow ANTICLOCKWISE (maths convention,
//                                                           used here)
//   atan(x, y)   0 points UP,    angles grow CLOCKWISE    (Book of Shaders)
//
// So wedge 0 sits across the RIGHT direction, and for the polygon that means
// a flat edge on the right side. (A first try used atan(x, y), which put the
// flat edge on top instead; both are valid.)
//
// What + 0.5 does: without it, floor(angle / slice) puts a wedge BORDER
// exactly on the 0 direction, with wedges running from there. With it, the
// borders move by half a wedge (36 degrees at N = 5), so wedge 0 is CENTRED
// on the 0 direction: 36 degrees either side of straight right. The same "+ 0.5
// picks the nearest centre" as cellId. It matters in step 2: each wedge's
// flat edge is measured from the wedge's centre line, so the centre must be
// where you want a flat side.
//
// (Half a wedge one way and half a wedge the other give the same picture,
// which is why it can look like a small turn in either direction.)
//
// No seam where atan jumps from PI to -PI: at those two angles sliceId comes
// out N apart, and mod(..., N) folds them to the same wedge.
//
// * STEP 2 — EVERY WEDGE IS PANEL 3'S HALF-PLANE
//
// Each wedge gets a normal pointing along its own centre line, and the
// pixel measures against that wedge's flat edge with panel 3's formula:
//
//   centerAngle = sliceId * slice                          the middle of this wedge
//   normal      = vec2(cos(centerAngle), sin(centerAngle))  length 1, pointing out
//   dist        = dot(pos, normal) - size                  one half-plane per wedge
//
// N half-planes, each used only inside its own wedge, make the polygon.
// (The Book of Shaders writes the same thing as cos(angle - centerAngle) *
// length(pos): the same dot product, in polar form.) mod is not needed any
// more, because cos and sin do not care whether sliceId is negative.
//
// The predictions:
//
//   size = 0.5   the distance from the middle to each FLAT EDGE (the
//                apothem). The corners are further: half a wedge, 36
//                degrees, off the normal, so 0.5 / cos(36 degrees) = 0.62
//   the rings    POINTED outside the corners. A pixel past a corner still
//                only measures to its own wedge's straight edge, so the
//                rings are straight lines that meet at a point where two
//                wedges meet. The true nearest point there is the corner,
//                which would give round rings, like panel 0's box. So
//                outside the corners this is a little SHORT of the real
//                distance: fine for a fill, slightly off for a wide glow
//
// * WHY THE SHAPE BREAKS WITHOUT + 0.5
//
// The normal must point along the middle of the SAME wedge the pixel is in.
// Without + 0.5, floor(angle / slice) makes wedge k run from k * slice to
// (k + 1) * slice, so k * slice is that wedge's starting BORDER, not its
// middle. Each wedge then measures against an edge whose normal points
// along its border. Near the far side of the wedge the pixel is almost a
// whole wedge (72 degrees) off the normal; dot() there is only cos(72) =
// 0.31 of the length, so the edge is pushed out to 0.5 / 0.31 = 1.6 away.
// The edges no longer meet and the shape turns into a pinwheel of spikes.
//
// Two ways to keep the shape, both line the normal up with the wedge again:
//
//   floor(angle / slice + 0.5) * slice    wedges centred on 0: a flat edge
//                                         on the right (what the code does)
//   (floor(angle / slice) + 0.5) * slice  wedges starting at 0: a CORNER on
//                                         the right, the polygon turned by
//                                         half a wedge
//
// Either is a correct polygon; they just differ in which way it faces.
//
// (The numbers in step 2 are for N = 5: a 72-degree wedge, 36 to a corner.
// In general a wedge is 360 / N degrees and a corner is half that.)
//
// * STEP 3 — DIFFERENT N, AND WHERE IT IS NOT A TRUE DISTANCE
//
// N = 50 looks like a circle, and its diameter is 1.0, the height of the
// size-0.5 box: size is the distance to each flat edge, and with 50 tiny
// edges the corners are only 0.5 / cos(3.6 degrees) = 0.501 out. A polygon
// with many sides IS a circle of radius size, to the eye.
//
// The square check: at N = 4, with size 0.5, the polygon and
// sdBox(pos, vec2(0.5)) fill exactly the same square, but sdBox's rings are
// ROUND outside the corners and the polygon's are pointed. Same shape,
// different field. sdBox is exact everywhere; the polygon is exact inside
// and along the faces, and too SMALL outside the corners.
//
// How much too small, straight out from a corner: the pixel's own wedge
// measures it at an angle of half a wedge, so it reports only cos(180 / N
// degrees) of the true distance:
//
//   N              3      4      5      6      50
//   reported       0.50   0.71   0.81   0.87   0.998   of the true distance
//
// So FEWER sides means sharper corners and more pointed rings: a triangle's
// field is off by half right past its corners, a 50-gon by almost nothing.
// Panel 8's exact triangle fixes this for N = 3.
//
// Which glow would look right round the corners: sdBox's. glowFrom reads the
// distance outside the shape, and where the polygon reports too small a
// number the glow thinks the edge is nearer than it is and stays brighter
// for longer: the glow grows SPIKES out of each corner instead of rounding
// off. For a fill (coverage only reads the field right at the edge) the two
// are identical.
vec3 panelPolygon(in vec2 tileUv, in vec2 tilePixel) {
  vec2  pos      = panelPos(tileUv, tilePixel);
  float onePixel = panelOnePixel(tilePixel);
  float angle    = atan(pos.y, pos.x);             // direction: 0 = right, growing anticlockwise
  float N        = 5.0;                            // number of sides
  float slice    = TWO_PI / N;                     // one wedge's angle
  float sliceId  = floor(angle / slice + 0.5);     // WHICH wedge: 0 is centred on straight right
  float centerAngle = sliceId * slice;                           // the middle of this pixel's wedge
  vec2  normal      = vec2(cos(centerAngle), sin(centerAngle));  // that direction, length 1 (panel 3)
  float size        = 0.5;                                       // middle to each flat edge
  float dist        = dot(pos, normal) - size;                   // panel 3's half-plane, one per wedge
  // float dist     = sdBox(pos, vec2(0.5));   // step 3's check: at N = 4, the same square, exact
  return finishPanel(paintField(dist, onePixel), tileUv, tilePixel);
}

// * PANEL 6 — FLOWER, RADIUS AS A FUNCTION OF ANGLE.
//
// The idea: a circle is "length(pos) - radius" with one radius. Let the
// radius depend on the angle instead, radius = base + amount * cos(angle * N),
// and the edge wobbles in and out N times: petals, gears, stars, all from
// level 1.1's shaping functions.
//
// This is NOT a true distance, and paintField shows it: the rings bunch up
// at the tips and spread in the dips. Good enough for a fill, not for a
// wide glow.
//
// Predict: swap cos for abs(cos) or a fract-based sawtooth from level 1.1.
// What happens to the petals?
vec3 panelFlower(in vec2 tileUv, in vec2 tilePixel) {
  return todoPanel(tileUv, tilePixel);
}

// * PANEL 7 — POLAR REPEAT.
//
// The idea: level 2's repeatDomain, but around a circle instead of along a
// grid. Fold the ANGLE into one slice with mod, rebuild pos from it, and
// draw a single small shape in that slice: it appears N times around the
// middle, like clock ticks or flower petals that are real circles.
//
// Bring rotate2d over from level 2 if you want the whole ring to turn.
//
// Predict: the shape in each copy, does it face outward, or all face the
// same way like panel 15's Ferris wheel car?
vec3 panelPolarRepeat(in vec2 tileUv, in vec2 tilePixel) {
  return todoPanel(tileUv, tilePixel);
}

// ===========================================================================
// ROW 3 — EXACT SHAPES, READ LINE BY LINE
// ===========================================================================

// * PANEL 8 — EQUILATERAL TRIANGLE (iq: sdEquilateralTriangle).
//
// The idea: the polygon from panel 5 again, but exact everywhere, including
// round rings outside the corners. It works by folding: a mirror fold
// (panel 4), then a fold across a slanted line, until every pixel is
// measuring against the SAME one edge, then panel 2's clamp to stop at the
// corner.
//
// We will read iq's six lines one at a time.
//
// Predict: compare its rings with panel 5's N = 3 outside the corners.
vec3 panelTriangle(in vec2 tileUv, in vec2 tilePixel) {
  return todoPanel(tileUv, tilePixel);
}

// * PANEL 9 — PIE (iq: sdPie).
//
// The idea: a circle cut to an angle, like a pie chart slice or a Pac-Man.
// A mirror fold, the circle's distance, panel 2's segment for the straight
// edge, and max() to keep the side that is inside both.
//
// Animate the opening angle and it chomps.
//
// Predict: at an opening of half a turn, what is the shape?
vec3 panelPie(in vec2 tileUv, in vec2 tilePixel) {
  return todoPanel(tileUv, tilePixel);
}

// * PANEL 10 — HEART (iq: sdHeart).
//
// The idea: a mirror fold, then two cases. The top lobes are a circle; the
// pointed bottom is the distance to a segment. An if picks which one this
// pixel is nearer to. Many "complicated" exact shapes are just this: a fold,
// and a few known pieces.
//
// Make it beat with level 2's pulse (divide pos, multiply the distance back).
//
// Predict: which line of the formula would you change to make the lobes
// rounder?
vec3 panelHeart(in vec2 tileUv, in vec2 tilePixel) {
  return todoPanel(tileUv, tilePixel);
}

// * PANEL 11 — ELONGATE.
//
// The idea: pos - clamp(pos, -h, h) stretches ANY shape by cutting it open
// in the middle and inserting a straight section, without distorting the
// ends. A circle becomes a capsule or a rounded rectangle, and the field
// stays a true distance, unlike stretching by dividing pos (panel 12).
//
// Predict: elongate a circle by h = (0.3, 0.0), then by (0.3, 0.2). What
// are the two shapes, and do you already know another way to draw them?
vec3 panelElongate(in vec2 tileUv, in vec2 tilePixel) {
  return todoPanel(tileUv, tilePixel);
}

// ===========================================================================
// ROW 4 — WHEN IT IS NOT A DISTANCE, AND PUTTING SHAPES TO USE
// ===========================================================================

// * PANEL 12 — A FAKE DISTANCE.
//
// The idea: the obvious ellipse, a circle with pos divided by a different
// amount on x and y, LOOKS right as a fill. But it is not a distance: there
// is no single number to multiply back (level 2's scale rule needs one), so
// the rings bunch up on one axis and spread on the other, and an outline
// drawn from it comes out thick and thin.
//
// Show the problem with paintField and an outline, then the usual cheap
// fix: multiply back by the SMALLER of the two scales. It is not exact, but
// it never overestimates, which is what glows and outlines need.
//
// Predict: is the fake distance too big or too small along the long axis?
vec3 panelFakeDistance(in vec2 tileUv, in vec2 tilePixel) {
  return todoPanel(tileUv, tilePixel);
}

// * PANEL 13 — AN ICON FROM PARTS.
//
// The idea: no new maths. Build a small icon (a key, a house, a padlock)
// from this level's shapes with level 2's booleans: union with min, cut
// with max(a, -b), round and hollow with row 1's tricks. Drawn with
// paintShape, so the glow wraps the whole icon as one shape.
//
// Predict before building: which shapes, and which booleans, in what order?
// Sketch it on paper first.
vec3 panelIcon(in vec2 tileUv, in vec2 tilePixel) {
  return todoPanel(tileUv, tilePixel);
}

// * PANEL 14 — SHAPE ZOO.
//
// The idea: level 2's panel 13 again (repeat, cellId, hash21), but each
// cell picks WHICH shape to draw from its random number, so the panel shows
// this level's shapes side by side, each turning at its own tilt.
//
// New tool: choosing between functions with if, from a number. GLSL ES 1.00
// has no arrays of functions, so it is a short chain of ifs.
//
// Predict: why does every cell still fit, even though the shapes all have
// different sizes? (Or does it?)
vec3 panelShapeZoo(in vec2 tileUv, in vec2 tilePixel) {
  return todoPanel(tileUv, tilePixel);
}

// * PANEL 15 — MORPH TOUR.
//
// The idea: level 2's morph (mix of two distances), chained. Every few
// seconds blend from one shape to the next: circle, rounded box, triangle,
// heart, and back. Use level 1.1's shaping functions for the timing so it
// eases in and out instead of sliding at constant speed.
//
// Predict: halfway between a circle and a triangle, is the mixed shape a
// true distance? Check with paintField.
vec3 panelMorphTour(in vec2 tileUv, in vec2 tilePixel) {
  return todoPanel(tileUv, tilePixel);
}

// * DISPATCH — panel index in, colour out.
vec3 drawPanel(in int index, in vec2 tileUv, in vec2 tilePixel) {
  if (index == 0)  return panelRoundedBox(tileUv, tilePixel);
  if (index == 1)  return panelRingOnion(tileUv, tilePixel);
  if (index == 2)  return panelSegment(tileUv, tilePixel);
  if (index == 3)  return panelHalfPlane(tileUv, tilePixel);
  if (index == 4)  return panelMirrorFold(tileUv, tilePixel);
  if (index == 5)  return panelPolygon(tileUv, tilePixel);
  if (index == 6)  return panelFlower(tileUv, tilePixel);
  if (index == 7)  return panelPolarRepeat(tileUv, tilePixel);
  if (index == 8)  return panelTriangle(tileUv, tilePixel);
  if (index == 9)  return panelPie(tileUv, tilePixel);
  if (index == 10) return panelHeart(tileUv, tilePixel);
  if (index == 11) return panelElongate(tileUv, tilePixel);
  if (index == 12) return panelFakeDistance(tileUv, tilePixel);
  if (index == 13) return panelIcon(tileUv, tilePixel);
  if (index == 14) return panelShapeZoo(tileUv, tilePixel);
  return panelMorphTour(tileUv, tilePixel);
}

// * THE GRID — the same as levels 1.1, 1.2 and 2.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
  vec2 uv        = fragCoord / iResolution.xy;          // 0..1 across the window
  vec2 grid      = vec2(PANELS_ACROSS, PANELS_DOWN);
  vec2 cell      = uv * grid;
  vec2 tileId    = floor(cell);                         // which panel
  vec2 tileUv    = fract(cell);                         // where inside it, 0..1
  vec2 tilePixel = grid / iResolution.xy;               // one screen pixel, in panel units

  // Reading order, 0 top-left: GL's y points up, so the row is flipped.
  int index = int(tileId.x) + int((PANELS_DOWN - 1.0) - tileId.y) * int(PANELS_ACROSS);

  fragColor = vec4(drawPanel(index, tileUv, tilePixel), 1.0);
}

// STUCK? `pnpm test:shaders` will tell you about syntax and type errors without
// you having to hunt for a blank screen in the browser.
