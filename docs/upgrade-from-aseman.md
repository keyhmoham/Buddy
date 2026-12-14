# Upgrading a deployment from Aseman to Buddy

The project was renamed, and the messenger backend then moved out of Buddy into
the Decillion node. What that means for a deployment that predates both:

- **Environment variables.** Every `ASEMAN_*` variable the payments gateway reads
  (`ASEMAN_GATEWAY_DATABASE_URL`, `ASEMAN_BALE_*`, …) is still read; it is copied to
  the `BUDDY_*` name unless that one is set. The log says which ones it used.
  Rename them in the service settings when convenient. Without this the Bale
  payment button disappears from the wallet, because the gateway no longer sees
  its tokens.
- **Messengers.** Synapse, the mautrix bridges and the unified chat gateway are no
  longer part of Buddy. The app calls the Decillion node's `messenger.*` actions
  instead, so `BUDDY_SERVER_NAME`, `BUDDY_BRIDGES`, `BUDDY_TELEGRAM_*` and the
  `MESSENGER_BASE_URL` build setting are gone, and so is the `/data` volume that held
  Synapse's media. Logins to Telegram, WhatsApp and the rest are made again on the
  node, from Buddy's Messengers page. What the old container left in its database
  (the `buddy` schema, `buddy_*` roles, Synapse's tables) is no longer read; drop
  it when you are sure the node has taken over.
- **Database.** The payments gateway keeps its records in the `gateway` schema
  (`gateway.bale_payments`), unchanged, so a payment already made is still found.
  Its other tables from the old gateway (`gateway.users`, `gateway.agent_access`)
  are no longer used.
- **Sessions and local storage.** Sessions signed under the old name stop
  working and browser storage keys changed (`buddy.*`): people sign in again.
- **Routes.** The payments gateway is under `/_buddy/v1` (`/health`, `/session`,
  `/payments/bale…`); everything else that used to be there answers 404.
