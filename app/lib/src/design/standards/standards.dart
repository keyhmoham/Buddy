import 'rule.dart';

/// The limits every interface has to stay in, whoever designs it.
///
/// Nothing here names a theme, a page or a design language. Each entry is a
/// kind of value a designer decides (the size of reading text, the length of
/// a movement) with the range in which it still works for people, the reason,
/// and the document it comes from. The customization layer picks one of these
/// for each of its values, and the guard holds every theme to it.
abstract final class Standards {
  // -- Text -----------------------------------------------------------------

  /// Text read in lines: messages, posts, descriptions.
  static const readingText = RangeRule(
    14,
    20,
    step: .5,
    why: 'Smaller reading text tires the eyes, larger leaves too few words '
        'on a phone line.',
    source: StandardSource.platformText,
  );

  /// The smallest text there is: times, counters, notes under a field.
  static const smallText = RangeRule(
    11,
    15,
    step: .5,
    why: 'Below 11 points text cannot be read at arm\'s length.',
    source: StandardSource.platformText,
  );

  static const labelText = RangeRule(
    12,
    17,
    step: .5,
    why: 'A label is read at a glance, so it cannot be the smallest text.',
    source: StandardSource.platformText,
  );

  static const leadText = RangeRule(
    15,
    22,
    step: .5,
    why: 'The name of a row stands out from the text under it.',
    source: StandardSource.platformText,
  );

  static const headingText = RangeRule(
    17,
    28,
    step: .5,
    why: 'A heading leads a section without pushing its content off a phone.',
    source: StandardSource.platformText,
  );

  static const titleText = RangeRule(
    20,
    40,
    step: .5,
    why: 'A title is the largest text and still fits a phone in one line.',
    source: StandardSource.platformText,
  );

  /// Line height of running text, as a multiple of its size.
  static const readingLineHeight = RangeRule(
    1.3,
    2,
    step: .05,
    unit: StandardUnit.ratio,
    why: 'Lines closer than this run into each other, and scripts with marks '
        'above and below (Persian, Arabic) are cut.',
    source: StandardSource.wcagTextSpacing,
  );

  /// Line height of a single line: a title, a label, a button.
  static const headingLineHeight = RangeRule(
    1.1,
    1.6,
    step: .05,
    unit: StandardUnit.ratio,
    why: 'Tighter lines cut the marks of Persian and Arabic letters.',
    source: StandardSource.wcagTextSpacing,
  );

  static const letterSpacing = RangeRule(
    -1,
    2,
    step: .05,
    why: 'Joined scripts break apart and Latin letters touch outside this.',
    source: StandardSource.wcagTextSpacing,
  );

  static const strongWeight = RangeRule(
    500,
    900,
    step: 100,
    unit: StandardUnit.weight,
    why: 'What leads the eye is heavier than the text around it.',
    source: StandardSource.platformText,
  );

  static const textWeight = RangeRule(
    400,
    900,
    step: 100,
    unit: StandardUnit.weight,
    why: 'Thin letters disappear at the sizes of an interface.',
    source: StandardSource.platformText,
  );

  /// The widest a column of text may be.
  static const readingWidth = RangeRule(
    480,
    900,
    step: 10,
    why: 'Past about 80 letters in a line the eye loses the next one.',
    source: StandardSource.wcagReading,
  );

  // -- Colour ---------------------------------------------------------------

  /// A ground text stands on.
  static const ground = ColorRule(
    why: 'Text can only be checked against a ground that nothing shows '
        'through.',
    source: StandardSource.wcagContrast,
  );

  /// A colour that marks what can be pressed or what state something is in.
  static const signal = ColorRule(
    why: 'It must stand out from the ground it lies on.',
    source: StandardSource.wcagShapes,
  );

  /// A colour that covers something and may let it through.
  static const veil = ColorRule(
    opaque: false,
    why: 'It darkens what is behind an open panel.',
    source: StandardSource.wcagShapes,
  );

  /// The contrast text is held to.
  static const textContrast = RangeRule(
    4.5,
    12,
    step: .5,
    unit: StandardUnit.ratio,
    why: 'Text needs 4.5 to 1 against its ground; 7 to 1 for people with '
        'low vision.',
    source: StandardSource.wcagContrast,
  );

  /// The contrast of icons, edges of fields and other shapes with a meaning.
  static const shapeContrast = RangeRule(
    3,
    9,
    step: .5,
    unit: StandardUnit.ratio,
    why: 'A shape that means something needs 3 to 1 against its ground.',
    source: StandardSource.wcagShapes,
  );

  // -- Space ----------------------------------------------------------------

  static const gap = RangeRule(
    0,
    64,
    step: .5,
    why: 'Space groups what belongs together; more than this and a phone '
        'shows nothing else.',
    source: StandardSource.spacingGrid,
  );

  static const tightGap = RangeRule(
    0,
    12,
    step: .5,
    why: 'What belongs together stays closer than what does not.',
    source: StandardSource.spacingGrid,
  );

  /// The edge between content and the side of the window.
  static const pageMargin = RangeRule(
    8,
    40,
    step: 1,
    why: 'Content that touches the edge is cut by round corners, and wide '
        'edges leave no room on a phone.',
    source: StandardSource.spacingGrid,
  );

  /// A factor on all space at once.
  static const spaceScale = RangeRule(
    .7,
    1.4,
    step: .05,
    unit: StandardUnit.ratio,
    why: 'Tighter than this, targets touch each other; looser, a phone shows '
        'half as much.',
    source: StandardSource.spacingGrid,
  );

  static const density = RangeRule(
    -2,
    1,
    step: .5,
    unit: StandardUnit.plain,
    why: 'Two steps denser is the last that keeps controls usable with a '
        'pointer.',
    source: StandardSource.wcagTarget,
  );

  // -- Size -----------------------------------------------------------------

  /// What a finger presses, with the room around it.
  static const touchTarget = RangeRule(
    44,
    64,
    step: 1,
    why: 'A finger covers about 9 mm: smaller targets are missed.',
    source: StandardSource.touchTarget,
  );

  /// What a mouse presses.
  static const pointerTarget = RangeRule(
    24,
    56,
    step: 1,
    why: 'Even a pointer needs 24 pixels, or room around the target.',
    source: StandardSource.wcagTarget,
  );

  /// The drawn height of a control; its target may be larger.
  static const controlHeight = RangeRule(
    32,
    64,
    step: 1,
    why: 'Lower controls cut their own label when the person makes text '
        'larger.',
    source: StandardSource.wcagTarget,
  );

  static const barHeight = RangeRule(
    44,
    88,
    step: 1,
    why: 'A bar holds touch targets and still leaves the page its room.',
    source: StandardSource.touchTarget,
  );

  static const icon = RangeRule(
    12,
    40,
    step: .5,
    why: 'Smaller icons lose their inside, larger ones stop being icons.',
    source: StandardSource.wcagShapes,
  );

  static const portrait = RangeRule(
    16,
    120,
    step: 1,
    why: 'A face smaller than this cannot be told from another.',
    source: StandardSource.wcagShapes,
  );

  static const line = RangeRule(
    0,
    4,
    step: .25,
    why: 'A thicker line reads as a block, not as an edge.',
    source: StandardSource.wcagShapes,
  );

  static const iconLine = RangeRule(
    1,
    3,
    step: .25,
    why: 'Thinner lines break up on ordinary screens.',
    source: StandardSource.wcagShapes,
  );

  /// How much of the window a message takes before its text wraps.
  static const messageWidth = RangeRule(
    .55,
    .92,
    step: .01,
    unit: StandardUnit.percent,
    why: 'Narrower messages break after every word, wider ones no longer '
        'show whose they are.',
    source: StandardSource.wcagReading,
  );

  /// A factor on all icons at once.
  static const iconScale = RangeRule(
    .8,
    1.4,
    step: .05,
    unit: StandardUnit.ratio,
    why: 'Smaller icons lose their inside, larger ones do not fit their '
        'buttons.',
    source: StandardSource.wcagShapes,
  );

  static const width = RangeRule(
    0,
    1600,
    step: 1,
    why: 'Wider than the largest window class nothing is gained.',
    source: StandardSource.windowSizes,
  );

  static const sidePane = RangeRule(
    240,
    480,
    step: 4,
    why: 'A list beside a page needs a name in one line and leaves the page '
        'the larger half.',
    source: StandardSource.windowSizes,
  );

  // -- Shape ----------------------------------------------------------------

  static const corner = RangeRule(
    0,
    48,
    step: .5,
    also: [999, 9999],
    why: 'Rounder corners cut into what a box holds; a full pill is allowed.',
    source: StandardSource.rendering,
  );

  /// A corner as a share of the side it cuts: at .5 the box is a circle.
  static const cornerShare = RangeRule(
    0,
    .5,
    step: .01,
    unit: StandardUnit.ratio,
    why: 'Past half the side there is nothing left to round.',
    source: StandardSource.rendering,
  );

  static const elevation = RangeRule(
    0,
    24,
    step: .5,
    why: 'Higher shadows spread past the thing that casts them.',
    source: StandardSource.rendering,
  );

  // -- Light and glass ------------------------------------------------------

  /// How solid a surface under text is.
  static const surfaceOpacity = RangeRule(
    .6,
    1,
    step: .01,
    unit: StandardUnit.percent,
    why: 'What shines through a thinner surface makes text on it unreadable.',
    source: StandardSource.wcagContrast,
  );

  /// Opacity of something that carries no text.
  static const tint = RangeRule(
    0,
    1,
    step: .01,
    unit: StandardUnit.percent,
    why: 'From not there to solid.',
    source: StandardSource.rendering,
  );

  /// Opacity of a control that waits: it may look quiet, not absent.
  static const waiting = RangeRule(
    .3,
    1,
    step: .01,
    unit: StandardUnit.percent,
    why: 'What cannot be pressed right now must still be seen.',
    source: StandardSource.wcagShapes,
  );

  static const blur = RangeRule(
    0,
    40,
    step: .5,
    why: 'A phone cannot blur further while something moves.',
    source: StandardSource.rendering,
  );

  static const shadowBlur = RangeRule(
    0,
    60,
    step: .5,
    why: 'A wider shadow is no longer seen and still has to be drawn.',
    source: StandardSource.rendering,
  );

  static const shadowOffset = RangeRule(
    -16,
    32,
    step: .5,
    why: 'A shadow further away no longer belongs to its box.',
    source: StandardSource.rendering,
  );

  static const filter = RangeRule(
    0,
    2.5,
    step: .05,
    unit: StandardUnit.ratio,
    why: 'Stronger filters clip colours and change what they mean.',
    source: StandardSource.wcagContrast,
  );

  /// Grain, sheen and other marks over a surface.
  static const texture = RangeRule(
    0,
    .6,
    step: .01,
    unit: StandardUnit.percent,
    why: 'Texture is under text everywhere: stronger, it is read as noise.',
    source: StandardSource.wcagContrast,
  );

  // -- Movement -------------------------------------------------------------

  /// The answer to a press.
  static const responseTime = RangeRule(
    0,
    300,
    step: 10,
    unit: StandardUnit.milliseconds,
    why: 'An answer later than this feels like a missed press.',
    source: StandardSource.motionLength,
  );

  /// Something opening, closing or moving across the page.
  static const travelTime = RangeRule(
    0,
    600,
    step: 10,
    unit: StandardUnit.milliseconds,
    why: 'A longer movement makes the person wait for it.',
    source: StandardSource.motionLength,
  );

  static const motionScale = RangeRule(
    0,
    1.6,
    step: .05,
    unit: StandardUnit.ratio,
    why: 'Slower than this, every step in the app waits for its movement.',
    source: StandardSource.motionLength,
  );

  static const pressScale = RangeRule(
    .85,
    1.1,
    step: .01,
    unit: StandardUnit.ratio,
    why: 'A target that shrinks or grows more moves away from the finger.',
    source: StandardSource.wcagMotion,
  );

  static const lift = RangeRule(
    0,
    12,
    step: .5,
    why: 'Larger movement under the pointer can make people dizzy.',
    source: StandardSource.wcagMotion,
  );

  static const slide = RangeRule(
    -48,
    48,
    step: 1,
    why: 'Things that come from further away can make people dizzy.',
    source: StandardSource.wcagMotion,
  );

  static const focusRing = RangeRule(
    0,
    6,
    step: .5,
    why: 'Who uses a keyboard must see where they are; 0 leaves the ring to '
        'the system.',
    source: StandardSource.wcagFocus,
  );

  // -- Behaviour ------------------------------------------------------------

  static const flag = FlagRule(
    why: 'On or off.',
    source: StandardSource.rendering,
  );

  /// How many places a bar at the bottom or side can offer.
  static const destinationsMin = 2;
  static const destinationsMax = 5;

  static ChoiceRule choice(List<String> choices, String why) =>
      ChoiceRule(choices, why: why, source: StandardSource.rendering);
}
