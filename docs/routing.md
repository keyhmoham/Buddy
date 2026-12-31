# Addresses of the pages

Every page of Tooti has an address: `/chats/telegram/-100123`, `/settings/appearance`,
`/store/agents`. On the web it is what the address bar shows, so a page can
be reloaded, kept, sent to someone and gone back to. On a phone the same
addresses lead from page to page, without being seen.

The router is [go_router](https://pub.dev/packages/go_router), the one the
Flutter team maintains.

## Where things are

| File | What it holds |
| --- | --- |
| `shared/navigation/app_paths.dart` | The address of every page, as a constant or a function. Nothing else writes an address by hand |
| `shared/navigation/app_routes.dart` | What a feature calls to open one: `AppRoutes.current` |
| `app/router/app_router.dart` | The router: signing in, the public pages, the app in its frame |
| `app/router/place_routes.dart` | The places: chats, explore, settings, and what opens from their lists |
| `app/router/over_pages.dart` | The pages that open over a place |
| `app/router/space_pages.dart` | Those of a space or a room: work, routines, computer, files, previews, apps |
| `app/router/messenger_pages.dart` | Those of a messenger chat: profile, people, media, links, search |
| `app/router/network_pages.dart` | What the networks show: found pages, posts, reels, stories |
| `app/router/over_page.dart` | What such a page is: its path, its shape on the window, the pages under it |
| `shared/navigation/chat_parts.dart` | The parts of a chat's page: the chat, its desk, the tabs of its library |
| `app/router/app_place.dart` | Which place an address is, and how it shares the window |
| `app/router/page_history.dart` | The browser's back and forward |

## Two kinds of pages

**A place** is what the tabs of a phone and the rail of a wide window lead to,
with what opens from its list.

| Address | Page |
| --- | --- |
| `/` | The first place: Chats on a phone, Explore on a wide window |
| `/chats`, `/chats/assistant` | The list, the assistant |
| `/chats/<account>` | A direct chat |
| `/chats/<network>/<chat>` | A chat of a connected messenger |
| `/chats/spaces/<space>`, `/chats/spaces/<space>/<room>` | A space, a room in it |
| `/chats/spaces/<space>/<room>/<thread>` | A thread of a room; without one, its main conversation |
| …`/desk`, …`/library/<tab>` after any chat or room | Its desk, a tab of its library |
| …`/chat` after a room, …`/feed` after a space | The conversation, where a phone opens on the desk |
| `/chats/personal`, `/chats/rooms`, `/chats/messengers/<network>` | The list on one of its tabs |
| `/explore/<tab>?q=…` | Explore on a tab, with what is searched for |
| `/explore/chats/…` | A chat beside the results it was found in |
| `/settings`, `/settings/<page>` | You, and a page of it |
| `/tabs/<id>` | A tab that a theme adds |

**A page over a place** fills a phone, and is a panel at the side of a wide
window with the place still under it. Opened by a link, it stands over the first
place, or over the page it belongs to.

| Address | Page |
| --- | --- |
| `/people/<id>`, `/agents/<id>`, `/apps/<id>`, `/spaces/<id>`, `/rooms/<id>` | The profile of each |
| `/people/<id>/followers`, `/people/<id>/following` | Who follows someone, and whom they follow |
| `/rooms/<id>/work`, `/rooms/<id>/routines/<tab>` | What the agents of a room do, and what is planned |
| `/spaces/<id>/computer`, `/files/<path>`, `/previews/<page>`, `/apps/<app>`, `/feed`, `/add-app` | What a space has, each after `/spaces/<id>` |
| `/chats/<network>/<chat>/profile`, `/people/<id>`, `/media`, `/links`, `/search` | What is about a messenger chat, each after the chat |
| `/found/<network>/<kind>/<id>/<tab>`, `/reels`, `/stories/<network>/<id>` | What a network shows |
| `/posts/<id>`, `/following/<network>`, `/channels`, `/requests` | The feed and those one follows |
| `/store/<tab>`, `/themes`, `/themes/studio/<tab>`, `/my-agents/<tab>`, `/my-agents/<id>/chat` | The store and what the person made |
| `/tasks/<tab>`, `/widgets/<space>`, `/notifications/<tab>`, `/music`, `/music/player`, `/music/queue` | The person's own |
| `/chats/new`, `/messengers`, `/messengers/connect/<network>`, `/setup` | Starting a chat, connecting an account |
| `/devices`, `/shared-folders`, `/account/<page>` | The account |
| `/search/<tab>`, `/pages/<id>`, `/developer/<page>`, `/admin/<page>` | The search, a page of a theme, the consoles |

A tab may always be left out: the page then opens on its first.

One person and one project of the node stand over their list in the
administration, also when a link leads there: `/admin/users/<id>/<part>` and
`/admin/projects/<id>/<part>`. The part is a `UserTab` or a `ProjectTab`, and
may be left out.

`/login`, `/signup` and `/sso/complete` sign in; `/pricing` and `/how-it-works`
are open to everyone.

An address says which page it is, never how it is laid out. The width of the
window decides that (`PlaceLayout`), so changing it changes no address.

## Opening a page

```dart
AppRoutes.current.open(context, AppPaths.person(id), known: name); // over this one
AppRoutes.current.go(context, AppPaths.settings);                  // in place of it
AppRoutes.current.move(context, AppPaths.store('apps'));      // the same page, another part
AppRoutes.current.correct(context, AppPaths.space(id));             // what the address named is gone
AppRoutes.current.openChat(context, chat);                         // beside its list, or over the tabs
```

`known` is what the page can show before it has read anything, such as a name.
It is not in the address and is gone after a reload, so a page must be able to do
without it: it reads what it shows by the ids in its address.

What is not a page (a menu, a question, a form that hands back an answer, a
call, a picture in full) has no address. Back closes it before it leaves the
page.

## The parts of a page

A tab or a section is a part of its page: it has a path of its own, a link opens
the page on it, and going to another changes the address in place. The page
takes the name of its part and tells of another (`tab` and `onTab`), and its
route calls `move`. It never writes an address itself.

A chat's page has parts whichever kind of chat it shows. `ChatParts` holds which
one is there, `ChatPartScope` brings it the one of the address, and
`_withParts()` in `place_routes.dart` gives each of the pages the same ones.

## Adding a page

1. Its address in `AppPaths`.
2. Its line in `overPages()` or in the list of what it belongs to
   (`spacePages()`, `messengerChatPages()`, `networkPages()`), or its route in
   `placeRoutes()`. `tabbed()` makes the lines of a page with tabs. A page that
   belongs over another goes in the `under` of that one. `OverShape` says what it
   is on the window: a panel, the whole window, a form, or pictures over it.
3. Its address in `test/app/router/addresses_test.dart`, which opens each one by
   itself on a phone and on a wide window. It fails when a page is missing there.

Do not start an address with what the web server keeps for itself: `/v1`, `/fed`,
`/healthz`, `/_tooti`, `/welcome`, and the folders of the build (`/assets`,
`/canvaskit`, `/icons`, `/pieces`).

## Signing in

Who opens an address without being signed in gets `/login?from=<address>` and is
led there afterwards. Only an address of the app itself is followed. A company's
sign-in page gets it as `return` and hands it back to `/sso/complete`. After
signing out the next person starts at the first place, not where the last one
was.

## The browser

`PageHistory` stands between the router and the browser and makes its back button
do what the one of a phone does: close what is open over a page first, go back
where the app's own arrow goes back, and never return to the sign-in page. The
tabs of a phone and the parts of the rail are pages in the history; the parts of
a page and the words of a search are not, they change the address in place.

The web server answers an address it has no file for with the app
(`location /` in `app/deploy/nginx.conf`). Any other server in its place must do
the same, or a reload finds nothing. The landing page's host sends such an
address on to the app's own ([landing-and-app-domains.md](landing-and-app-domains.md)).
