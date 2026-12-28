# Music

One player plays the music of every chat: a messenger's (Telegram, WhatsApp, Bale and the rest) and Decillion's
rooms and direct chats. A track is a message's audio that is not a voice note; a voice note keeps playing where it
stands (`AudioBubble`), and the two never sound together.

Code: `app/lib/src/shared/music/` (the player and its screens), `features/music/` (the library),
`features/messengers/data/messenger_music.dart` and `features/conversation/data/room_music.dart` (how a message or a
file becomes a track).

## How it works

* **One engine** (`MusicEngine`, `just_audio`), made when the first track is played and gone with the account. One
  `musicPlayerProvider` holds what plays: the queue, the place in it, repeat, shuffle and speed. The position is its
  own stream (`musicPositionProvider`), because only the seek bars need it.
* **A card in a message** (`MusicTrackCard`) never plays by itself. A tap starts the player on that track, and the
  music of the same chat follows it in the queue: newest first, a page at a time, as the chat's `audio` library is
  read from its network (`MusicSource`). A tap on another track of the same chat only moves along the queue.
* **The small player** (`MusicPlayerHost`) is above every page, outside the navigator, as Telegram's: the pages go
  down under it and nothing is covered. Tapping it opens the full player (`MusicPlayerPage`): cover, seek bar,
  shuffle, previous, play, next, repeat, speed, and the queue in a sheet.
* **All my music** (`MusicLibraryPage`, in the You tab and the queue sheet) looks through the spaces of Decillion and
  the person's chats, the busiest first, 24 at a time, and lists what it found newest first. A tap plays it with this
  list as the queue.
* **The browser's media controls** (lock screen, media keys) show the track and reach the player through the Media
  Session API (`system_controls_web.dart`). Other platforms have no hook yet.

## What it cannot do

* **No chat is kept on the node.** A chat's music is asked of its network when needed, so a network that cannot search
  old messages (see [messenger-search.md](messenger-search.md)) shows only what it can read quickly. The library says
  how many chats it looked through and offers to go on.
* **No tags.** Messengers send a file name, not ID3 tags: "Artist - Title.mp3" gives both, anything else is the title
  without its extension, and the line under it is who sent it. No cover either: each track has the colours of its name.
* **Streamed, not saved.** The player reads the address of the file; it keeps nothing on the device.
* **Not tried on a device.** The tests play it with an engine that makes no sound.
