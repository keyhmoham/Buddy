# The live connection

One open request carries everything that changes on the node
(`LiveConnection`, `core/live/live_connection.dart`). The node says *that*
something changed; the app reads it again if someone is looking at it. The
protocol and the list of topics are in `docs/live.md` of DecillionAIOS.

A page in the background, a provider nobody watches and an app that is not on
screen ask for nothing.

## Following something

```dart
final spaceBotsProvider = FutureProvider.autoDispose.family<List<Bot>, String>((ref, space) {
  ref.follow(const {'members'}, space: space);
  return ref.watch(tootiServiceProvider).fetchSpaceBots(space);
});
```

There is one way for each case, and a test names every file that builds a
reader of its own:

| What it is | Use |
| --- | --- |
| Something read from the node and shown as it is | `ref.follow`: reads it again when the topic is announced, at most twice a second |
| A `Notifier` that puts what it reads together with more | `ref.keepRead` in `build`: reads now and after each change, never twice at once |
| An event that carries the change itself (who types, an answer being written) | `ref.hear`: nothing is read |
| What is followed changes while the notifier lives (another thread, another space) | a `LiveReader` (`core/live/live_reader.dart`) it closes and opens again |

When an event carries something a running read will also bring, call
`LiveReader.overtaken()`: the read began earlier and would put back what was.
What is new on the node needs a topic there first.

## A change the node has not agreed to

A pin shows the moment it is tapped, but the lists that are read meanwhile do
not have it, and the node may refuse it. `Wanted` (`core/live/wanted.dart`) keeps
what the person asked for apart from the node's copy:

* what is shown is the copy with the wanted value laid over it, so nothing has to
  be put back when the node refuses;
* one ask of a thing is under way at a time, and of quick taps the last one wins;
* once the node agrees, the copy gets the value. A list that was asked for before
  that is not taken: it is read again (`chatsProvider`, `notifyPrefsProvider`), or
  keeps what the chat said by itself (`MessengerRepository`).

What a person does to a chat (pin, mute, mark read, delete) goes through one
place for each kind of chat: `chatsProvider` for Decillion's own,
`MessengerRepository` for the messengers'. The list, the open chat and the
profiles all use it and show what it has.

The row of a chat says what is left of it: its newest message that is not deleted,
the time of that one, and the unread ones among the rest. The node answers that for
Decillion's own chats, so a deletion only has the list read again
(`ChatsNotifier.reread`). A messenger's deletion names one message and no more, so
`MessengerRepository` works it out from what it holds and asks where that does not
tell (`messenger_repository/deleting.dart`). A deletion is final: an older copy that
arrives later does not bring the message back.

## Sent and seen

Every chat, Decillion's own and the messengers', draws the ticks of what the
person wrote with one widget (`MessageTicks`, `shared/widgets/message_ticks.dart`)
from one kind of value (`Receipt`, `domain/models/receipt.dart`): a clock while it
is on its way, one tick once it is sent, two once anyone else has seen it.

* **One mark for each chat.** `readMarksProvider` (`data/repositories/read_marks.dart`)
  keeps how far anyone else has read a chat: a room or thread by its id, a direct
  chat by the other side's, a messenger's chat by its own. A message is seen once
  the mark reaches its place, so a read moves one number, however many messages it
  covers. Marks only move forward.
* **A read draws only the ticks that turn.** A tick watches the answer for its own
  message, not the marks. The events that carry a read (`read`; `direct` with
  `read` in its data; a messenger's `read`) lead to no request and to no page or
  list being built again.
* **Never more than is known.** A chat whose network does not tell who read it has a
  receipt with no chat, and stays at one tick. The person's own notes have none.
* **Read means seen on screen.** `RoomChat.onRead` is called when the end of the
  list is on screen, on the page on top, while the person uses the app. Only that
  marks a chat read. A new kind of chat passes `receiptOf` and `onRead`, and answers
  "Seen by" through `RoomChatActions.readersOf`.

## When it does not connect

| `LiveMode` | What happened | What the app does |
| --- | --- | --- |
| `streaming` | The node writes into one open answer | Nothing is asked |
| `asking` | A proxy holds streams back: no first event within 8 s | One request at a time waits up to 25 s for the next change |
| `unheard` | An older node, or no way through | Each follower reads again at the pace it names (`unheard:`, a minute unless it says so), and the connection is tried again |
| `off` | Signed out, or in the background | Nothing |

After a break the node sends what was missed; when it no longer knows, it sends
`reset` and what is on screen is read again.

A change is announced once. If the read it leads to does not reach the node (a
dropped connection, the proxy's error page), the API client says so
(`TootiApiClient.onUnreached`) and the connection has everything on screen read
again after 2 s, 4 s and so on, five times at most. A read that the offline cache
answered counts too. An answer of the node itself, also a refusal, does not.

It is a signed `POST` whose answer stays open, not a WebSocket: it passes every
proxy a request passes, is signed like any request, and nothing has to be sent
the other way.

## What still asks on a clock

A test lists them all (`app/test/architecture_test.dart`), with the reason:

* "still here": a call, a computer someone is looking at;
* the numbers and logs of the machine, while an admin has that page open;
* other servers that announce nothing: a payment through Bale, a sign-in window
  of another site;
* clocks on the screen, which ask nothing.
