# Platform brand name

The Decillion node can be renamed with `DECILLION_BRAND_NAME` (and `DECILLION_BRAND_HANDLE`). Tooti follows it.

- At start the app shows the name it kept from the last launch, then asks the node (`POST /v1/settings/brand`, no login) and keeps the answer: `{name, agent, handle}`. A node without the action leaves "Decillion". See `app/lib/src/core/brand/brand.dart`.
- A text people read never spells the name. In the `.arb` files it is the placeholder `{brand}` (pass `Brand.shown`; the default is «دسیلیون» in Persian). In code use `Brand.name` / `Brand.shown`, or `Brand.say(text)` for a whole English sentence. Everything that goes through `l10n.data(...)` is already passed through `Brand.say`.
- The assistant's own name and handle come from the account (the node renames them); do not hard-code them.
- A change of name redraws the app once. A client built for another business (`PlatformMode.active`) keeps its own name.
- `test/brand_guard_test.dart` fails when a new text in code or in the `.arb` files spells the name; the few kept ones are counted there and may only go down.
- The app's own name (Tooti) is not the platform's name and stays.
