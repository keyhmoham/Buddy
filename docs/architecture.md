# How the app is built

Buddy follows [Flutter's guide to app architecture](https://docs.flutter.dev/app-architecture/guide):
a data side of services and repositories, a UI side of views and view models,
and data that flows one way, from the data side to the screen. The UI side is
split by feature, because the app has 25 of them.

The rules below are read from the imports by `app/test/architecture_test.dart`.
A change that breaks one fails the tests with the line to look at.

## Layers

A folder of `app/lib/src` may import itself and what stands under it, nothing
above it.

| Folder | What is in it | May use |
| --- | --- | --- |
| `app` | Start of the app: the material app, the shell, `composition.dart` (makes every service once) and `router.dart` (opens the pages) | everything |
| `features` | What a person does with the app, one folder each | all but `app` |
| `shared` | Parts that several features show: rich text, media, agent cards, avatars, the UI kit | `elpian` and below |
| `elpian` | The engine that runs the programs of apps and themes | `design`, `core` |
| `design` | The design: standards, themes, tokens, the parts every page is made of. See [theming.md](theming.md) | `core` |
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
  view model (a `ChangeNotifier`) that can be tested without a screen, such as
  `features/themes/presentation/theme_studio_model.dart`.
* **A feature uses only features before it** in the list of the architecture
  test, so there are no circles. To open a page of a later one it asks
  `AppRoutes` (`shared/navigation/app_routes.dart`), which `app/router.dart`
  answers.
* **Only the data side talks to a server.** `package:http`, web sockets and
  the database are imported in `core`, `data` and `features/<name>/data`.
* **The session goes to the node and nowhere else.** A post, a message or a
  theme can name any address, so whoever sends the headers of the session asks
  `NodeAddress.headersFor` first.
* **No file is longer than a thousand lines.** The engine and the list of all
  emoji are the exceptions.

## Not there yet

* About 270 places in the pages still call a service themselves instead of
  going through a view model. They work and are tested as they are; move one
  when you change it.
* `features/messengers/presentation/bridged_chat_page.dart` is the old chat
  page of the messengers. Chats open in the shared room page now, and this one
  is only a fallback behind a switch.
