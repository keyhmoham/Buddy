# How the app is built

Tooti follows [Flutter's guide to app architecture](https://docs.flutter.dev/app-architecture/guide):
a data side of services and repositories, a UI side of views and view models,
and data that flows one way, from the data side to the screen. The UI side is
split by feature, because there are many of them.

It is made of Flutter's usual parts, one for each job:

| Job | Library | Where to look |
| --- | --- | --- |
| State, and who needs what | [Riverpod 3](https://riverpod.dev) | [State](#state) |
| States with several fields | [freezed](https://pub.dev/packages/freezed) | the same |
| Changes on the server | one live connection to the node | [live.md](live.md) |
| Requests | `http`, in `TootiApiClient` | `core/network` |
| What is kept for offline | `sembast` | [offline-cache.md](offline-cache.md) |
| Addresses of the pages | `go_router` | [routing.md](routing.md) |
| Rules for the code | `flutter_lints`, strict types, `dart format` | `app/analysis_options.yaml` |

The rules below are read from the code by `app/test/architecture_test.dart`.
A change that breaks one fails the tests with the line to look at.

## Layers

A folder of `app/lib/src` may import itself and what stands under it, nothing
above it.

| Folder | What is in it | May use |
| --- | --- | --- |
| `app` | Start of the app: the material app, the shell, `router` (which page is at which address, see [routing.md](routing.md)) | everything |
| `features` | What a person does with the app, one folder each | all but `app` |
| `shared` | Parts that several features show: profiles, rich text, media, agent cards, avatars, the UI kit | `elpian` and below |
| `elpian` | The engine that runs the programs of apps and themes | `design`, `core` |
| `design` | The design: standards, themes, tokens, the parts every page is made of. See [design-rules.md](design-rules.md) and [theming.md](theming.md) | `core` |
| `data` | Services (one per server) and repositories (what the app knows, and keeps up to date) | `domain`, `core` |
| `domain` | Models: plain data, no widgets | `core` |
| `core` | Network, cache, language, storage, small helpers. Knows nothing of Tooti's own things | nothing |

## A feature

```text
features/<name>/
├── data/          # what only this feature fetches or keeps
├── domain/        # its models and rules, without widgets
└── presentation/  # pages, view models, widgets
```

Only the folders a feature needs exist.

* **A page shows and passes on.** What it knows is in a provider, what it does is
  a method of that provider's notifier. The page watches the one, calls the
  other and tells the person how it went.
* **A provider holds no widget** and no `BuildContext`, so it is tested without a
  screen; a page holds no answer of the server.
* **A feature uses only features before it** in the list of the architecture
  test, and no file needs one that needs it, so there are no circles. To open a
  page of a later feature it asks `AppRoutes`
  (`shared/navigation/app_routes.dart`) for its address, which
  `app/router/app_navigation.dart` answers ([routing.md](routing.md)).
* **Only the data side talks to a server.** `package:http`, web sockets and
  the database are imported in `core`, `data` and `features/<name>/data`.
* **The session goes to the node and nowhere else.** A post, a message or a
  theme can name any address, so whoever sends the headers of the session asks
  `NodeAddress.headersFor` first.
* **No file is longer than a thousand lines.** The engine and the list of all
  emoji are the exceptions.

## State

Everything that more than one widget needs, and everything that comes from the
node, is in a provider. Nothing is handed from page to page, and there are no
singletons.

* **To read something**, write a `FutureProvider` in `features/<name>/data`
  (`features/files/data/file_reads.dart`), or in `data/repositories` when several
  features need it (`my_places.dart`). `.family` for one of many, `.autoDispose`
  unless the app needs it all the time. Two pages that watch it share one request.
* **To change something**, an `AsyncNotifier` with a method for each thing a
  person can do (`features/posts/presentation/comments.dart`,
  `data/repositories/notify_prefs.dart`). It shows the change at once, shows what
  the node has when it refuses, and throws, so that the page can say so. Where
  lists are read again while a change is on its way, or people tap fast, use
  `Wanted`; see [live.md](live.md#a-change-the-node-has-not-agreed-to).
* **A page with several fields that change together** has a freezed state
  (`features/conversation/presentation/conversation.dart`). Run
  `dart run build_runner build` after changing one; the generated files are
  committed.
* **A list read page by page** is a `PagedNotifier` (`data/paged.dart`), and
  `NearEnd` (`design/widgets/near_end.dart`) asks for the next page.
* **What can change on the server** follows its topic:
  `ref.follow({'members'}, space: id)`. No page asks again on a clock; see
  [live.md](live.md).
* **What belongs to a person goes with them.** A provider that is not
  `.autoDispose` watches `accountIdProvider`, so that it starts empty for the
  next one. What a person typed or was shown is never in a `static` or a
  top-level variable: `draftsProvider` keeps what is not sent yet.
* **`setState` is for what only one widget knows**: what is typed, open, selected
  or on its way ([Flutter's line between the two](https://docs.flutter.dev/data-and-backend/state-mgmt/ephemeral-vs-app)).
  A widget that runs a program (a player, a web page, an app's frame) also owns
  the program it loads.
* **A `ChangeNotifier`** stays where one page or window makes it, owns it and ends
  it (the board of a desk, a live call), and for the messengers, whose thousands
  of chats are changed in place. The architecture test names them all.
* **A page loaded on first use** (`deferred as`) is opened by a function beside
  its import, never from inside a `mixin`: the release build for phones fails on it.
* **After an `await`**, a widget or a provider may be gone. Check `mounted` or
  `ref.mounted` before `ref`, and take what must still be done (signing out,
  taking an app back) from `ref` before the `await`.
* **In a test**, `TestApp` (`test/support/test_app.dart`) is the app with a node
  that is played.

`context.read(provider)` is for functions that open something and have only a
context. A widget uses `ref`: `watch` while it builds, `read` in what a tap does.

## One place for each thing

Look here before writing a new one:

| For | Use |
| --- | --- |
| A profile of anyone or any place | `shared/profile` ([rules](design-rules.md#profiles)) |
| A picture of someone | `AppAvatar`, `LetterTile` |
| A row, card, section, empty page | `design/widgets/page_parts.dart`, `row_parts.dart` |
| The main button of a page or form, the one card that stands out | `WideButton` or `FilledButton`, `SoftCard(lit: true)` ([rules](design-rules.md#what-makes-it-beautiful)) |
| A chip to press, a word to read | `AppChip` and `AppChips`, `AppTag` |
| A field, a choice, a box to tick | `AppTextField`, `AppChoiceField` or `SettingsChoiceRow`, `AppCheckRow` |
| A value to copy | `CopyBox` |
| A sheet, a dialog, a menu | `showAppSheet`, `showAppDialog`, `showAppMenu` or `AppPopupMenuButton` |
| A list of actions, a choice of one | `showActions`, `showSettingsChoice`; an agent: `pickBot` |
| A form, a question, a warning | `showAppForm`, `askText`, `askFirst` (`design/widgets/app_form.dart`) |
| What a sheet or panel holds | `SheetBody`, `PanelScaffold` with a `PanelHeader` |
| A list under or over something that stays | `ScrollEdges` |
| A page of the developer or admin console | `shared/console` |
| A size of a file, "5 minutes ago", 12.4K | `core/utils/format_bytes.dart`, `agoOf`, `shortCount` |
| Telling the person something | `say(…)` in a page, `context.showMessage(…)` elsewhere |
| What went wrong, in words | `errorText(e)` (`core/utils/error_text.dart`) |
| A link to another site | `ExternalLink` (`shared/links`) |
| The next page of a list | `PagedNotifier`, `NearEnd` |
| Music in a message, a player, a queue | `shared/music` ([music.md](music.md)) |
| Media in an app's or an agent's frontend | `SpaceMedia` (`features/tools/presentation/runtime/tool_media.dart`) |
| Digits of the language | `localDigits(context, …)`, `appDigits(…)` |
| Text in both languages | the `.arb` files; `inlineText` and `inLanguage` for one that is said once |

## Clean code

* Delete what nothing uses, in the same change: the widget, its strings, its
  test, its line in the docs.
* A second copy of something becomes a shared part, in the lowest layer that has
  all it needs.
* A name says what a thing is for the app, not how it is made or what it
  replaced. No `new_`, `v2`, `helper` or `manager`.
* A comment says why. What the code does, the code says.
* No made-up data outside the tests: what the server does not tell is not shown.
* `dart format` with the width of `app/analysis_options.yaml`, and an analyzer
  that says nothing. `.git-blame-ignore-revs` names the commit that only formatted.
* A rule worth having is a test. These docs say why it is there.

## Not there yet

* 222 places in the pages still call a service themselves, nearly all of them
  the answer to a button. They work and are tested as they are. The architecture
  test holds their number: it may only go down, so move one when you change its
  page.
* A room's threads, the detail pages of the administration (one user, one
  project) and the detail pages inside other pages have no address of their own:
  a link leads to the page they open from.
