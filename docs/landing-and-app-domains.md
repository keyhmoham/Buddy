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

## Check after switching

- Messenger sign-in windows and sign-in with a provider (`/oauth.html`, `/sso/complete`): a provider app registered with a fixed return
  address needs `https://app.tooti.site/oauth.html` (and the SSO return) added next to the old one.
- Bale payments: the page calls `/_tooti/` on its own address, which works on the app address too; check a test purchase.
- Links the node prints for people (emails, invites) are built from the node's `DECILLION_PUBLIC_URL`. This was not traced for every
  kind of link, so open one of each after switching and make sure it lands on the app address.
