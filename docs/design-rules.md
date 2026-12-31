# Design rules

How a page of Tooti looks and behaves. [theming.md](theming.md) says how the
values are made and what a theme may change; this page says how to use them.
Rules marked ✓ are held by a test: `test/ui/design_rules_test.dart` reads the
source, `ui_audit_test.dart` and `theme_matrix_audit_test.dart` draw the pages in
every theme, and `test/l10n/persian_audit_test.dart` draws them in Persian.

## A page

* **One job, one main button.** What the page is for is its only strong button.
  Everything else is quiet, or in the one menu of the bar.
* **The top** is the name and at most three round buttons (`PageTop` on a tab,
  `PageAppBar` on a page).
* **Rows stand in cards** (`ListCard`, `AppRow`): picture, name, one line about
  it, and at the end one thing (a time, a count, a switch or a button).
* **Sections** have a small title in plain words (`SectionTitle`), never in
  capitals ✓.
* **Two levels at most.** Show the few things most people need; the rest is one
  tap further, not three
  ([progressive disclosure](https://www.nngroup.com/articles/progressive-disclosure/)).
* **What cannot be used is not shown.** A button without a function, a number
  nobody measured and an empty module do not belong on a page.
* **Opening something**: a choice in a menu, a task in a sheet, a thing of its
  own on a page. `showAppSheet` is a sheet on a phone and a panel on a desktop,
  and the only way to open one ✓.
* **A sheet belongs to its content.** On a phone the title, search and tabs
  scroll away with the list; only the main button (or the field to write in)
  stays. `SheetBody` and `PanelScaffold` do that, and keep the top still where
  there is room.
* **Where a list meets something that stays** (a bar, a search field, tabs, a
  main button) there are two rules, and `ScrollEdges` keeps both ✓. The list is
  cut a clear space (8) away from what stays, never at its edge. And what stays
  is flat until something is under it; then its surface turns to
  `palette.lifted`, and back when the list is at its start again. That is
  Material 3's lift on scroll
  ([app bars](https://m3.material.io/components/app-bars/guidelines),
  [the colour](https://github.com/material-components/material-components-android/blob/master/docs/components/TopAppBar.md)):
  a change of colour, not a shadow. The space is our own rule, as our fields and
  tabs are rounded shapes on the bar. `PageAppBar`, `SheetBody` and
  `PanelScaffold` do it already. The bars that float over a chat and the tab bar
  of a phone have a surface of their own at all times and stay as they are.
* **No page draws its own controls** ✓. Every dialog, row, chip, choice, tab,
  menu, field and table is one of [the parts](architecture.md#one-place-for-each-thing),
  so a change to one changes all of them, and a theme reaches everything.

## What makes it beautiful

The look was set by the sign-in page and holds for every page. Beauty here is
order first and light second: a quiet page with one thing that shines. All of it
is in the shared parts, so a page gets it by using them and adds nothing itself.

1. **One thing shines.** The main button is lit: a run of the accent with a soft
   glow under it. Every `FilledButton` and filled round button is, from the theme
   ✓; `WideButton` is the one at the end of a sheet, a form or a page. Whatever
   stands beside it is `quiet`, tonal or a text button. Two lit buttons side by
   side cancel each other out.
2. **One card stands out.** What a page is about (the balance, the day, the form)
   may be one `SoftCard(lit: true)`: a breath of the accent at its top, a thin
   edge and a wide soft shadow. At most one on a page ✓. Lists stay flat; when
   everything is lifted, nothing is.
3. **Depth is light, not dirt.** A shadow is wide, faint and in the accent, never
   a dark line under a box. No page writes a shadow or a gradient of its own for
   a button or a card.
4. **What is chosen slides.** The mark of a tab bar, of the navigation and of two
   halves moves to the new place, it does not jump ✓. A card or a form that gets
   longer grows (`AnimatedSize`). Movements last 150 to 300 ms, stop for a person
   who asks for less, and never make anyone wait.
5. **A field shows its kind.** An email, a password, a phone number and an address
   have their sign at the start, from `keyboard` and `obscure` alone ✓. Give
   `icon` where another field has one everybody knows; a field without one is
   better than a guess. The fill of a field stays grey, so it is seen as a place
   to write.
6. **Help stands where it is needed.** "Forgot password?" is under the password,
   not at the end of the page. The way out of a problem is beside the problem.
7. **An arrow means onward.** `WideButton(onward: true)` leads into something new,
   and points the way the page reads. A button that saves or sends has none.
8. **An empty place is friendly.** Its icon stands in soft rings (`IconRings`), as
   the parrot does. `NothingHere`, `PanelEmpty` and `SettingsEmpty` do it.
9. **Tints have colour.** The quiet areas are a light tone of the accent, not a
   grey, and there is one tone for all of them (`palette.soft`).
10. **One character.** The parrot speaks on the sign-in page, the creature is the
    assistant. No other page gets a figure, a pattern or a decoration.

A theme sets how strong the light is (`surface.light`); a flat design such as
Paper, Fluent or High contrast has none. Words on a lit button keep the contrast
of the theme along the whole run ✓.

Before adding something for its looks, ask what it tells the person. When the
answer is nothing, leave it out.

These are held by `test/ui/look_test.dart`.

## Forms

* **The name of a field stands above it** ✓ and stays there while the person
  writes; what is inside an empty field is only an example (`AppTextField`,
  `AppChoiceField`). A name inside the field is gone when it is needed most
  ([placeholders](https://www.nngroup.com/articles/form-design-placeholders/)).
* **A short form is a sheet** (`showAppForm`): title, fields, one button at the
  bottom that names what it does. One question is `askText`; a yes or no is
  `askFirst`.
* **What is wrong stands at the field**, or above the button when it is about the
  whole form, and what was written stays.
* **A choice** of two to four short things is `SegmentedTabBar`, of two or three
  that split a whole card `SegmentedTabBar(even: true)`, of several at
  once `AppChips`, of a long list `SettingsChoiceRow`, which opens a sheet.
* What most people never change is behind "More options" (`ConsoleFold`).

## Consoles

The developer and admin pages use the same parts through `shared/console`:
`ConsoleFrame` for the page, `ConsoleList` and `ConsoleRow` for what is in it,
`ConsoleTable` only where columns are compared. A row says what it is and its
state in one word (`AppTag`); what can be done with it is in its one menu.

## Sizes

| | Values | Asked for as |
| --- | --- | --- |
| Text ✓ | 24 title, 20 heading, 16 names, 15 body, 13 second line, 12 notes | `context.text.body` |
| Weight ✓ | 500 tabs and chips, 600 buttons, 700 names and titles | `context.weight(600)` |
| Space ✓ | steps of 4; sides of a page 16, of a row 12 | `context.space(8)`, `context.insets(…)` |
| Corners ✓ | panels and sheets 28, cards 20, fields 16, small boxes 12, buttons and chips round | `context.style.shape(…)` |
| Touch | at least 44 by 44 | `context.metrics` |
| Icons ✓ | one set of line icons, `AppIcons` | `context.iconSize(20)` |
| Width | a column of text is at most 640 wide | `context.metrics` |

Never write the bare number ✓: a theme could not move it, and no standard would
hold it.

## Colour

* Colours come from `context.palette` and have a job (`card`, `ink`, `soft`,
  `strong`), so light, dark and every theme are right without more work.
* The accent marks what is chosen, what is new, the main button and the one card
  a page is about. It is not decoration.
* Text has a contrast of 4.5 to 1, marks 3 to 1 ✓. Colour is never the only sign:
  a state also has a word or an icon
  ([WCAG 1.4.1](https://www.w3.org/TR/WCAG22/#use-of-color)).
* Every built-in theme offers the same 21 accents
  (`design/customization/accents.dart`). A new theme picks its first one there
  and brings no list of its own.

## The logo

The parrot has one drawing, `tool/logo/render.js`, which writes every icon and
launch picture, and the same lines in the app (`shared/brand/tooti_bird.dart`),
where it stays sharp and can move. Change both together.

* `TootiLogo` is the sign before a title: on the three tabs of home (Chats,
  Explore, You), and beside the name (`AppBrand`). No other page has it. It is not mirrored in Persian and not in the accent.
* `TootiParrot` is the one that lives, on the sign-in page only: it repeats the
  name that is written and lifts its wing in front of its eye at a password. It
  never says or keeps anything of a password. As a figure it looks to the form,
  so there it is mirrored.
* On a phone it stands behind the card of the form and holds on to its edge
  (`AuthCard`).
* The web splash, the launch screens of Android and iOS and `TootiSplash` are one
  picture on the colour of the page, light and dark; a test holds the colours
  together. A phone cannot know the theme picked in the app before it runs, so
  its launch screen follows the device; the web splash starts in the colour the
  app was last seen in.

## Avatars

`AppAvatar` draws every picture of a person, an agent, a space, a room or a chat,
`LetterTile` a letter where there is no account behind it. Without a picture
both show the gradient of their name (`design/tokens/avatar_colors.dart`), the
same one everywhere, in the theme's shape. No page draws one of its own.

## Profiles

There is one profile, `shared/profile`, for people, agents, spaces, rooms, groups
and channels, of Decillion and of every messenger:

1. picture, name and one line of status;
2. up to four actions, the most important first; the rest go to the menu;
3. modules, always in the order of `ProfilePlace`: facts, stories, media, about,
   rooms, members, posts, details, note, leave;
4. for someone of a network, what they posted, read on as it is scrolled to
   (`ProfileFeed`).

What a network or a kind does not have is left out, not shown greyed. A new kind
of profile is a `ProfileModel` (reads and changes) and a function that turns it
into a `ProfileView`; it does not get a page or a look of its own.

## Posts, stories and reels

* A post of a network is a `NetworkPost`, whichever it is: the picture from edge
  to edge first, or the words first. A grid of pictures is made of `FoundTile`.
* Someone with stories has a `StoryRing`: in the accent while there is something
  new, quiet after.
* On a picture or video that fills the page the controls are white on a dark
  veil (`OnVideoButton`), in every theme. That is the only place with colours of
  its own.

## States

| State | Part |
| --- | --- |
| Loading | `Skeleton…` in the shape of what comes; a spinner only inside a button or a small group |
| Nothing there | `NothingHere` on a page, `PanelEmpty` in a panel, `SettingsEmpty` in a group: what is missing, why, and the way on |
| Failed | what went wrong in plain words (`errorText(e)`, never the exception ✓) and a way to try again; what was loaded before stays |
| Changing | shown at once, taken back with a message when the server refuses |
| Dangerous | in the danger colour, last on the page, and asked about first (`askFirst`) |

## Words

* Short, in sentence case, and about the reader: "Your messages", not "User
  messages". A button says what it does.
* An agent is an "agent" and an app an "app". Tooti never says "bot" to a person.
* No name of a technology, no code of an error without a sentence before it.
* Every text exists in English and Persian ✓; see
  [localization.md](localization.md). Layouts use start and end, never left and
  right.

## Phone, tablet, desktop

* Under 600 wide the places are at the bottom; from there on they are a rail and
  a list stands beside the page it opens.
* The same parts and the same order on all sizes; a wide window shows more at
  once, not something else.
* A person can make the text larger, so nothing with text in it has a fixed
  height. All movement stops for a person who asks for less.

## Before a page is done

1. `flutter test test/ui test/l10n test/architecture_test.dart`
2. Look at it in English and Persian, light and dark, on a phone and in a wide
   window, empty and with much too long names.
