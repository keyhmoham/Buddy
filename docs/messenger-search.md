# Searching messengers from Explore

Explore searches Buddy as the person types, and their messengers when they press Search. Code: `app/lib/src/features/explore/network/`.

- **What can be searched** comes from the node: `finds` of each network in `messenger.platforms` (`FindOffer`: the kind, whether it is public or the person's own, whether it shows something popular for no words, whether it uses an allowance or may cost the account). A tab nobody can fill does not show.
- **Asking** (`NetworkSearch`): one `messenger.find` is one kind on one account, at most two at a time per account. Each network fills in, fails or asks to wait on its own. New words drop answers to the old ones; answers are held in memory only.
- **Which networks**: the badge row. Telegram, Bluesky, Discord, Slack, Zulip, IRC, Google Messages, Google Voice, Signal and WhatsApp (own contacts) start on; Messenger and Instagram start off. Kinds marked `careful` (X, LinkedIn, Discord servers, WhatsApp channels) need a yes after a warning. The choice is kept on the device (`buddy.find.sources`).
- **No mixed ranking**: answers are grouped by kind and the networks take turns inside a group, since their scores cannot be compared.
- **Telegram posts** use a daily allowance: Buddy asks what is left (`check`), shows it, and spends one only on a tap. Stars are paid only after a yes to the exact price. A `#hashtag` is free and runs at once.
- **Looking before joining**: `MessengerRepository.visit` opens a public chat on the normal chat page without adding it to the list, marking it read or giving agents access to it. A Join button stands where the composer goes.
- **Paid answers** (Telegram) carry a "Sponsored" label and are reported once seen and when tapped, as Telegram's terms ask of apps that show its search.
- **Sensitive media** is not loaded until the person asks for it.
- Left out on purpose: post search on X, LinkedIn, Instagram and Facebook through the person's login (their rules forbid it and accounts get suspended).
