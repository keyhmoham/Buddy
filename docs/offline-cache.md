# Offline cache

One cache, at the one place every request passes (`BuddyApiClient.call`), so every screen has it.

- **What is kept** (`core/cache/cache_policy.dart`): the answers of read actions — chat list, spaces and rooms, members, files and data lists, agents, the assistant's rooms/memory, messenger chats — and every conversation's **messages** (rooms `spaces.message_list`, direct chats and the assistant `users.dm_list`, bridged chats `messenger.history`). Writes, calls, typing, anything not on the list is never cached.
- **Messages** are one record per message in a per-chat log, merged page by page and by live messenger events. A page that does not touch what is cached replaces it (no false history across a gap); a message the node stops sending inside a page's range is dropped; the newest 400 per chat are kept, 150 chats, the rest least-recently-used first. Answers (docs) are capped at 800 / 16 MB.
- **Stale-while-revalidate**: `service.fromCache(() => service.fetchChats())` shows what the last visit kept (no network); the live read replaces it. Offline, the normal read itself falls back to the cache (`ApiResponse.stale`, `ReadCache.offline`).
- **Per account**: one encrypted database per account (`sembast`, AES-256-GCM, key in the system keychain / the web secure store); named by a hash of the account id. `BuddyApiClient.session` binds the cache: another account closes and **deletes** the previous account's database, a sign-out wipes it (also opened pictures and files), and an answer that arrives after the account changed is dropped. No keychain → no cache (never an unencrypted one).
- **Media is not kept in the database.** Pictures (`cached_image_io.dart`) and opened files (`blob_cache_io.dart`) are in the system's temporary folder, per account, trimmed to a budget, deleted on sign-out.
- Not built: sending while offline (an outbox); an offline banner (`ReadCache.offline` is the hook).
