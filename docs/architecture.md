# How the app is built

Buddy follows [Flutter's guide to app architecture](https://docs.flutter.dev/app-architecture/guide):
a data side of services and repositories, a UI side of views and view models,
and data that flows one way, from the data side to the screen. The UI side is
split by feature, because there are many of them.

The rules below are read from the imports by `app/test/architecture_test.dart`.
A change that breaks one fails the tests with the line to look at.

## Layers

A folder of `app/lib/src` may import itself and what stands under it, nothing
above it.

| Folder | What is in it | May use |
| --- | --- | --- |
| `app` | Start of the app: the material app, the shell, `composition.dart` (makes every service once) and `router.dart` (opens the pages) | everything |
| `features` | What a person does with the app, one folder each | all but `app` |
| `shared` | Parts that several features show: profiles, rich text, media, agent cards, avatars, the UI kit | `elpian` and below |
| `elpian` | The engine that runs the programs of apps and themes | `design`, `core` |
| `design` | The design: standards, themes, tokens, the parts every page is made of. See [design-rules.md](design-rules.md) and [theming.md](theming.md) | `core` |
| `data` | Services (one per server) and repositories (what the app knows, and keeps up to date) | `domain`, `core` |
| `domain` | Models: plain data, no widgets | `core` |
| `core` | Network, cache, language, storage, small helpers. Knows nothing of Buddy's own things | nothing |

## A feature

```text
features/<name>/
├── data/          # what only this feature fetches or keeps
├── domain/        # its models and rules, without widgets
└── presentation/  # pages, view models, widgets
```

Only the folders a feature needs exist.

* **A page shows and passes on.** What it knows and what it does belongs in a
  view model, a `ChangeNotifier` in `<page>_model.dart` that can be tested
  without a screen (`features/chats/presentation/chat_model.dart`,
  `features/themes/presentation/studio/theme_studio_model.dart`). The page
  listens to it, asks it to do things, and tells the person how it went.
* **A model holds no widget** and no `BuildContext`; a page holds no answer of
  the server.
* **A feature uses only features before it** in the list of the architecture
  test, and no file needs one that needs it, so there are no circles. To open a
  page of a later feature it asks `AppRoutes`
  (`shared/navigation/app_routes.dart`), which `app/router.dart` answers.
* **Only the data side talks to a server.** `package:http`, web sockets and
  the database are imported in `core`, `data` and `features/<name>/data`.
* **The session goes to the node and nowhere else.** A post, a message or a
  theme can name any address, so whoever sends the headers of the session asks
  `NodeAddress.headersFor` first.
* **No file is longer than a thousand lines.** The engine and the list of all
  emoji are the exceptions.

## One place for each thing

Look here before writing a new one:

| For | Use |
| --- | --- |
| A profile of anyone or any place | `shared/profile` ([rules](design-rules.md#profiles)) |
| A picture of someone | `AppAvatar`, `LetterTile` |
| A row, card, section, empty page | `design/widgets/page_parts.dart`, `row_parts.dart` |
| A sheet, a dialog, a menu | `showAppSheet`, `showAppDialog`, `showAppMenu` |
| A size of a file, "5 minutes ago", 12.4K | `core/utils/format_bytes.dart`, `agoOf`, `shortCount` |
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
* A rule worth having is a test. These docs say why it is there.

## Not there yet

About 229 places in the pages still call a service themselves instead of
through a view model. They work and are tested as they are. The architecture test
holds their number: it may only go down, so move one when you change its page.
