# Landing page at the main address, app on its own address

The web container serves two things: the Tooti app (Flutter web) and the landing page (`app/landing`, copied into the
image at `/welcome/`). Two settings in the repository's `.env` (read by `docker-compose.yml`) decide who answers where.

| Setting | Meaning |
| --- | --- |
| `TOOTI_APP_URL` | Where the landing page's "Open Tooti" buttons go, e.g. `https://app.tooti.site`. Empty: `/` (the app on the same address). |
| `TOOTI_LANDING_HOSTS` | Host names, space separated, that show the landing page at `/`, e.g. `tooti.site www.tooti.site`. Empty: no host does. |

Both empty (the default): nothing changes. The app answers on every host, and the landing page is only reachable at `/welcome/`.

Both set: the listed hosts answer with the landing page at `/`. Any other address on those hosts (`/sso/complete`, `/oauth.html`,
any path, or `/` with a query string such as an old invite link) is sent on to the same path on `TOOTI_APP_URL`. Every other
host, including `app.tooti.site` and the old address, keeps serving the app exactly as before, so nothing breaks on the way.

## Switching a server (Caddy in front, as on the live server)

1. DNS: `A` records for `tooti.site`, `www.tooti.site` and `app.tooti.site` pointing at the server.
2. Caddy: one block for the three names, forwarding to the web container's port (the same upstream the old block uses). Caddy keeps
   the `Host` header, which is what nginx tells the hosts apart by:

   ```
   tooti.site, www.tooti.site, app.tooti.site {
       reverse_proxy <same upstream as the old site block, e.g. localhost:3000>
   }
   ```

   Reload Caddy. Keep the old site block until people have moved.
3. `.env` of this repository: `TOOTI_APP_URL=https://app.tooti.site` and `TOOTI_LANDING_HOSTS=tooti.site www.tooti.site`.
4. `./tooti.sh up` (rebuilds the web image; the landing page is part of it).

If the node's connection address (`DECILLION_API_URL`, `DECILLION_WS_URL`) is unchanged, nothing else moves: the browser talks to nginx on
its own address, and nginx talks to the node.

## What a new app address means for people

A browser keeps its data per address. On `app.tooti.site` nobody is signed in yet, the offline cache starts empty, and an app
installed to the home screen from the old address stays a separate installation (it keeps working while the old address serves the
app). Web users sign in again once. The Android app does not depend on the web address.

## Checked in the code (nothing here was run against live accounts)

- **Node setting to change:** after a Google connect and after an enterprise SSO sign-in, the node sends the person back to
  `DECILLION_APP_URL` (the node's `.env`; default `http://localhost:3000`). Set it to `https://app.tooti.site` and restart the node.
  Until then people land on the old address, which still serves the app, so nothing breaks, they just return to the old origin.
- **Return addresses that stay as they are:** the Google callback (`/google/v1/oauth/callback`) and the SSO callback
  (`/sso/v1/callback`) are on the node's own address (`DECILLION_PUBLIC_URL`), so the addresses registered with Google and with
  identity providers do not change.
- **Return address that changes:** signing in to an MCP tool from the web app uses the page's own address (`https://app.tooti.site/oauth.html`).
  Providers that register clients themselves need nothing. A provider that makes someone create the OAuth client by hand (the app then
  shows the address to use) must be given the new address, and a tool already connected with a client created for the old address asks for it
  again the next time it signs in. Connections already made keep working: their tokens are on the node. A build can pin the address
  with the `kOAuthRedirectUri` define.
- **Bale payments:** the gateway sends nobody anywhere. The buyer pays inside Bale and the app polls `/_tooti/v1/payments/bale/{id}`
  on its own address, so there is no return address. Nothing to change.
- **Not found in the code:** no email or invite link builder that uses the web address; the only two places that use it are Google and SSO above.
  Do one test of each after switching.

## Legal and help pages

`app/landing` also holds `privacy.html`, `terms.html`, `support.html`, `how-it-works.html` and `pricing.html` (Persian,
and English with `?lang=en`). On the landing hosts they answer at `/privacy`, `/terms`, `/support`, `/how-it-works` and
`/pricing`; give those addresses to the app stores and to Google's consent screen, e.g.
`https://tooti.site/privacy?lang=en`. On the app's address `/privacy`, `/terms` and `/support` lead to the same pages, and
the app's sign-in page and Settings → About link to them. `/pricing` and `/how-it-works` there stay the app's own pages.
The English text of the policy and the terms is the one that applies; change both languages together.
