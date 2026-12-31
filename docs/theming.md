# Theming

Two layers, both in `app/lib/src/design`:

1. **Standards** (`standards/`) say what a value may be. They know nothing of
   Tooti, of themes or of any design language: a rule has a range or a list of
   choices, a reason and the document it comes from (WCAG 2.2, Apple's and
   Google's guidelines).
2. **Customization** (`customization/`) names everything about the design that
   can be changed. Each of these *props* has a rule from the first layer and a
   standard value: the design of the app as it is.

A **theme** is a list of changes to props. An empty theme is the app's own
design. The pages know no theme; they ask for the value of a prop.

```text
theme file ──▶ changes ──▶ Guard.settle ──▶ palette ──▶ Guard.relate ──▶ AppStyle ──▶ pages
               (asked)     each value to    colours      values that       (what is
                           its own rule     from accent  work together     drawn)
```

## Standards

`rule.dart` has the rules for one value: `RangeRule`, `ChoiceRule`,
`FlagRule`, `ColorRule`, `OrderRule`. A value outside its rule is not refused:
it becomes the nearest one that is allowed, and the finding says what was
asked, what stands instead and why.

`relation.dart` has the rules between values, for what is fine alone and does
not work together:

| Relation | Holds |
| --- | --- |
| `Contrast` | text 4.5 to 1 on every ground it stands on, marks 3 to 1, or more when the theme or the device asks for more |
| `Ground` | grounds that share their text are all light or all dark |
| `Ascending` | a title is never smaller or thinner than what it leads |
| `NestedCorners` | a box inside another is not rounder than the one around it |
| `FitsIn` | a bar is as high as what it holds |
| `LeavesRoom` | in a window 320 wide the text of a row keeps nearly half of it |

A person who asks the device for high contrast gets it in every theme, and one
who asks for less movement gets none, whatever the theme says.

## A theme file

```json
{
  "schema": "decillion.theme/v1",
  "meta": {"id": "user.evening", "name": "Evening", "author": "you"},
  "design": {
    "version": 2,
    "all":   {"shape.card": 12, "shape.button": 12},
    "dark":  {"color.page": "#100A14"},
    "phone": {"space.page": 12}
  },
  "accent": "purple"
}
```

* `all`, `light`, `dark`, `phone`, `tablet` and `desktop` are lists of changes.
  What is said for the light wins over what is said for the window, and both
  over what is said for all.
* `accent` is one of the accents every theme offers (below). `palettes` adds
  colours of the theme's own to them, each with an `id`, a `label` and an
  `accent`.
* `ui` lets a theme draw a part of the app itself, or add a page, with the
  Elpian engine. See `customization/theme_ui_spec.dart`.
* A file from before (without `design`) is read by `theme_pack_v1.dart` and
  turned into changes.
* A prop this version does not know is kept in the file and not used.
* The part `tokens` is written for the node and the other client, which read
  their colours there. The app does not read it when there is a `design`.

A program of a theme runs as the person who put the theme on: it can call the
node in their name. It never gets their session for another address.

## Accents

`customization/accents.dart` has the 21 accents of every theme: teal, cyan,
light blue, blue, indigo, deep purple, purple, pink, red, deep orange, orange,
amber, yellow, lime, light green, green, brown, warm grey, grey, blue grey and
ink. They are the colour families of
[Material](https://m2.material.io/design/color/the-color-system.html), with teal
in the tone the app was designed in. Each has a deeper tone for the light and a
lighter one for the dark, and the guard moves both until they can be read.

A built-in theme only names the accent it starts with. The one a person picked
stays when they change between built-in themes; a theme made by someone comes
with its own.

## Theme Studio

`features/themes` lets a person make a theme without knowing a prop:

* **The picture** (`studio_canvas.dart`) shows real parts of the app, light and
  dark at once with a line to drag between them. Tapping a part opens only its
  props (`domain/studio_part.dart`). On a phone it scrolls away with
  the tools; undo, redo and Save stay at the bottom.
* **Feel** moves many props together: a pad for corners and space, and sliders
  for depth, glass, voice and movement (`domain/theme_dial.dart`).
* **Colour** has the accents, any colour, or the colour of a picture. **Style**
  starts from a theme or takes only its shapes. **All** has every prop, by group
  and with a search.
* Every change goes through the guard, so nothing here can break a standard; the
  shield under the name says when a value was moved and why.
* Undo and redo cover all of it, and an unfinished theme waits on the device
  (`data/theme_draft_store.dart`).

## Where a theme is kept

The theme that is on is stored on the device and in the metadata of the
logged-in session (`/theming`), whole, by
`features/themes/data/session_theme_sync.dart`. Another device of the same
person keeps its own.

## In a page

```dart
Container(
  padding: context.insets(const EdgeInsets.all(12)),   // spacing of the theme
  decoration: ShapeDecoration(
    color: context.palette.card,
    shape: context.style.shape(context.style(ShapeProps.inner)),
  ),
  child: Text('…', style: TextStyle(fontSize: context.text.body,
                                    fontWeight: context.weight(600))),
)
```

Write the number of the app's own design inside `context.space`, `insets`,
`corners`, `iconSize`, `weight` or `motion`; the theme moves it. A bare number
fails `test/ui/design_rules_test.dart`.

A theme also chooses the kind of corner: round, smooth or cut. So a box is a
`ShapeDecoration` with `context.style.shape(12)`, a picture is cut by
`CornerClip`, and a press has a `customBorder`. `BoxDecoration` and `ClipRRect`
only know round corners; the same test refuses them.

## A new prop

1. Take a limit from `Standards`, or add one with its source.
2. Add the prop to its group in `customization/props/` with the value of the
   app's own design, and to the list `all` of the group.
3. Ask for it where it is drawn: `context.style(ShapeProps.card)`.

Theme Studio shows it, theme files take it and the tests hold it to its rule
without more work. `test/extreme_packs.dart` draws the pages with every prop at
its least and at its most.

Charts in answers of agents (`shared/ui_kit`) keep their own sizes of text, and
a page of a document looks like paper in every theme.

## All props

### Colours

| Prop | What it is | Now | May be |
| --- | --- | --- | --- |
| `color.recipe` | Where colours come from | drawn | drawn, mixed, tonal |
| `color.accent` | Accent | from the accent | any colour |
| `color.tint` | Strength of tinted areas | 0.14 | 0.05 to 0.45 |
| `color.text_contrast` | Contrast of text | 4.5 | 4.5 to 12 |
| `color.shape_contrast` | Contrast of controls | 3 | 3 to 9 |
| `color.page` | Page | from the accent | any colour |
| `color.card` | Cards and rows | from the accent | any colour |
| `color.field` | Fields | from the accent | any colour |
| `color.island` | Floating bars | from the accent | any colour |
| `color.barrier` | Behind an open panel | from the accent | any colour |
| `color.ink` | Text | from the accent | any colour |
| `color.ink_secondary` | Second line of text | from the accent | any colour |
| `color.ink_muted` | Notes and times | from the accent | any colour |
| `color.ink_tab` | Tabs not chosen | from the accent | any colour |
| `color.accent_text` | Accent as text | from the accent | any colour |
| `color.icon` | Icon buttons | from the accent | any colour |
| `color.soft` | Chosen and tinted | from the accent | any colour |
| `color.on_soft` | Text on tinted | from the accent | any colour |
| `color.ask` | Ask row | from the accent | any colour |
| `color.divider` | Lines between rows | from the accent | any colour |
| `color.pane_line` | Lines between panes | from the accent | any colour |
| `color.outline` | Edges | from the accent | any colour |
| `color.avatar` | Letter avatars | from the accent | any colour |
| `color.on_avatar` | Letter in avatars | from the accent | any colour |
| `color.strong` | Main buttons and badges | from the accent | any colour |
| `color.on_strong` | Text on main buttons | from the accent | any colour |
| `color.track` | Tracks and rings | from the accent | any colour |
| `color.switch_off` | Switch turned off | from the accent | any colour |
| `color.success` | Done and fine | from the accent | any colour |
| `color.warning` | Needs attention | from the accent | any colour |
| `color.danger` | Errors and deletion | from the accent | any colour |
| `color.accent_second` | Second accent | from the accent | any colour |
| `color.warning_soft` | Warning area | from the accent | any colour |
| `color.on_warning_soft` | Text on a warning | from the accent | any colour |
| `color.bubble_in` | Messages of others | from the accent | any colour |
| `color.bubble_out` | Your messages | from the accent | any colour |
| `color.on_bubble_in` | Text of others | from the accent | any colour |
| `color.on_bubble_out` | Your text | from the accent | any colour |
| `color.grab` | Handle of a sheet | from the accent | any colour |
| `color.wall` | Behind messages | from the accent | any colour |
| `color.wall_near` | Glow at the top | from the accent | any colour |
| `color.wall_far` | Glow at the bottom | from the accent | any colour |
| `color.part.nav` | Navigation | from the accent | any colour |
| `color.part.top_bar` | Top bar | from the accent | any colour |
| `color.part.feed` | Explore and posts | from the accent | any colour |
| `color.part.chat` | Chats | from the accent | any colour |
| `color.part.desk` | Desk | from the accent | any colour |
| `color.part.admin` | Admin | from the accent | any colour |
| `color.part.market` | Store | from the accent | any colour |
| `color.part.auth` | Sign in | from the accent | any colour |
| `color.part.settings` | Settings | from the accent | any colour |
| `color.part.identity` | Names and marks | from the accent | any colour |
| `color.part.halo` | Ring of avatars | from the accent | any colour |
| `color.part.fab` | Floating button | from the accent | any colour |
| `color.part.links` | Links | from the accent | any colour |
| `color.part.bubbles` | Marks in messages | from the accent | any colour |

### Text

| Prop | What it is | Now | May be |
| --- | --- | --- | --- |
| `text.font` | Font | vazirmatn | vazirmatn, mono, serif, device |
| `text.number_font` | Font of numbers and times | vazirmatn | vazirmatn, mono, serif, device |
| `text.title` | Title of a tab | 24 | 20 to 40 |
| `text.heading` | Title of a page or sheet | 20 | 17 to 28 |
| `text.lead` | Names at the top | 16 | 15 to 22 |
| `text.body` | Messages and rows | 15 | 14 to 20 |
| `text.label` | Second lines and buttons | 13 | 12 to 17 |
| `text.small` | Times and badges | 12 | 11 to 15 |
| `text.line_reading` | Line height of running text | 1.45 | 1.3 to 2 |
| `text.line_long` | Line height of long answers | 1.75 | 1.3 to 2 |
| `text.line_row` | Line height in rows | 1.55 | 1.3 to 2 |
| `text.line_heading` | Line height of titles | 1.25 | 1.1 to 1.6 |
| `text.weight_title` | Weight of titles | 700 | 500 to 900 |
| `text.weight_strong` | Weight of names and buttons | 600 | 500 to 900 |
| `text.weight_medium` | Weight of tabs and chips | 500 | 400 to 900 |
| `text.spacing_title` | Space between letters of titles | 0 | -1 to 2 |
| `text.spacing_text` | Space between letters of text | 0 | -1 to 2 |

### Shape

| Prop | What it is | Now | May be |
| --- | --- | --- | --- |
| `shape.corners` | Kind of corner | round | round, smooth, cut |
| `shape.card` | Panels and large cards | 28 | 0 to 48, or round |
| `shape.inner` | Cards of rows | 20 | 0 to 48, or round |
| `shape.control` | Boxes inside a card | 16 | 0 to 48, or round |
| `shape.small` | Smallest boxes | 12 | 0 to 48, or round |
| `shape.button` | Buttons | 999 | 0 to 48, or round |
| `shape.chip` | Chips | 999 | 0 to 48, or round |
| `shape.tabs` | Tab bars | 999 | 0 to 48, or round |
| `shape.bar` | Floating bars | 999 | 0 to 48, or round |
| `shape.field` | Fields | 16 | 0 to 48, or round |
| `shape.menu` | Menus | 20 | 0 to 48, or round |
| `shape.dialog` | Dialogs | 28 | 0 to 48, or round |
| `shape.sheet` | Sheets | 28 | 0 to 48, or round |
| `shape.fab` | Floating button | 16 | 0 to 48, or round |
| `shape.fab_small` | Small floating button | 12 | 0 to 48, or round |
| `shape.bubble` | Messages | 18 | 0 to 48, or round |
| `shape.bubble_near` | Messages, on the side of the sender | 6 | 0 to 48, or round |
| `shape.avatar` | Avatars | 0.32 | 0 to 0.5 |
| `shape.icon_tile` | Tiles behind icons | 0.32 | 0 to 0.5 |
| `shape.line_card` | Edge of cards | 0 | 0 to 4 |
| `shape.line_button` | Edge of buttons | 0 | 0 to 4 |
| `shape.line_field` | Edge of fields | 0 | 0 to 4 |
| `shape.line_chip` | Edge of chips | 1 | 0 to 4 |
| `shape.line_float` | Edge of what floats | 0 | 0 to 4 |
| `shape.line_focus` | Edge of the field in use | 1.5 | 0 to 4 |

### Spacing

| Prop | What it is | Now | May be |
| --- | --- | --- | --- |
| `space.scale` | All space at once | 1 | 0.7 to 1.4 |
| `space.density` | How close controls stand | 0 | -2 to 1 |
| `space.page` | Sides of a page | 16 | 8 to 40 |
| `space.row` | Sides of a row | 12 | 8 to 40 |
| `space.row_gap` | Between picture and name | 12 | 0 to 64 |
| `space.between` | Between the rows of a list | 0 | 0 to 64 |
| `space.button` | Sides of a button | 18 | 8 to 40 |
| `space.field` | Sides of a field | 14 | 8 to 40 |

### Sizes

| Prop | What it is | Now | May be |
| --- | --- | --- | --- |
| `size.target` | Round buttons | 44 | 44 to 64 |
| `size.button` | Height of buttons | 44 | 44 to 64 |
| `size.field` | Height of fields | 48 | 44 to 64 |
| `size.row` | Height of rows | 64 | 48 to 96 |
| `size.tabs` | Height of tabs | 36 | 32 to 52 |
| `size.bar` | Height of the top bar | 48 | 44 to 88 |
| `size.navigation` | Height of the navigation | 64 | 52 to 88 |
| `size.navigation_tab` | Width of a place in the navigation | 72 | 56 to 96 |
| `size.avatar` | Pictures in rows | 44 | 28 to 64 |
| `size.icons` | All icons at once | 1 | 0.8 to 1.4 |
| `size.handle_width` | Width of the handle of a sheet | 36 | 24 to 64 |

### Surfaces

| Prop | What it is | Now | May be |
| --- | --- | --- | --- |
| `surface.card_opacity` | How solid cards are | 1 | 0.6 to 1 |
| `surface.overlay_opacity` | How solid sheets and panels are | 1 | 0.6 to 1 |
| `surface.bar_opacity` | How solid floating bars are | 1 | 0.6 to 1 |
| `surface.blur` | Blur behind glass | 0 | 0 to 40 |
| `surface.sheen` | Light on the edge of glass | 0 | 0 to 0.6 |
| `surface.backdrop` | Behind a page | plain | plain, glow |
| `surface.avatar_fill` | Avatars without a picture | gradient | gradient, flat, accent |
| `surface.avatar_ring` | Ring of avatars | none | none, line, colours |
| `surface.light` | Light on the main button and card | 1 | 0 to 1 |
| `surface.shadow_card` | Shadow of cards | 0 | 0 to 1 |
| `surface.shadow_button` | Shadow of buttons | 0 | 0 to 1 |
| `surface.shadow_float` | Shadow of what floats | 0.1 | 0 to 1 |
| `surface.shadow_bar` | Shadow of the bars of a chat | 0.08 | 0 to 1 |
| `surface.shadow_blur` | Softness of shadows | 16 | 0 to 60 |
| `surface.shadow_x` | Shadow to the side | 0 | -16 to 32 |
| `surface.shadow_y` | Shadow downwards | 6 | -16 to 32 |
| `surface.shadow_color` | Colour of shadows | from the accent | any colour |

### Buttons and fields

| Prop | What it is | Now | May be |
| --- | --- | --- | --- |
| `control.button` | Main button | accent | accent, soft, ink |
| `control.quiet_button` | Second button | soft | soft, outlined, plain |
| `control.fab` | Floating button | soft | accent, soft, ink |
| `control.field` | Fields | filled | filled, outlined, underlined |
| `control.tabs` | Tabs | pill | pill, separate, underline |
| `control.press` | Answer to a press | ripple | ripple, fade, none |
| `control.hover` | Strength of hover and press | 0.08 | 0.04 to 0.3 |
| `control.disabled` | What cannot be pressed | 0.38 | 0.3 to 1 |

### Layout

| Prop | What it is | Now | May be |
| --- | --- | --- | --- |
| `layout.home_tabs` | Places at the bottom of a phone | home.chats, home.explore, home.you | any order |
| `layout.settings_sections` | Parts of the settings | settings.account, settings.personal, settings.agents, settings.privacy, settings.about | any order |
| `layout.profile_entries` | Entries of the account menu | profile.wallet, profile.settings, profile.devices, profile.developer, profile.admin | any order |
| `layout.navigation` | Navigation of a phone | floating | floating, attached |
| `layout.navigation_names` | Names under the icons | always | always, chosen, never |
| `layout.assistant` | Assistant beside the navigation | end | start, end |
| `layout.titles` | Titles of pages | start | start, center |
| `layout.fab` | Floating buttons | end | start, end |
| `layout.rail` | Navigation of a wide window | start | start, end |
| `layout.list` | Rows of a list | joined | joined, apart, plain |
| `layout.dividers` | Lines between rows | yes | yes, no |
| `layout.reading_width` | Widest column of a page or a chat | 640 | 480 to 900 |
| `layout.list_width` | Width of the list beside a page | 360 | 240 to 480 |

### Chats

| Prop | What it is | Now | May be |
| --- | --- | --- | --- |
| `chat.wall` | Behind the messages | glow | glow, pattern, plain |
| `chat.bar` | Top of a chat | islands | islands, whole |
| `chat.tail` | Messages have a tail | no | yes, no |
| `chat.name_colours` | Each name in its own colour | no | yes, no |
| `chat.message_width` | Widest message | 0.744 | 0.55 to 0.92 |
| `chat.gap` | Between two messages | 6 | 0 to 12 |

### Movement

| Prop | What it is | Now | May be |
| --- | --- | --- | --- |
| `motion.scale` | Length of all movement | 1 | 0 to 1.6 |
| `motion.curve` | Kind of movement | gentle | standard, gentle, crisp, linear |
