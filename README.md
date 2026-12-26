# Buddy

The Buddy Flutter client: a federated social workspace app (chat, projects,
agents, apps, billing) talking to a **Decillion** node as its API.

```
Buddy/
├── app/        # Buddy Flutter client (web, iOS, Android, desktop) — see app/README.md
├── gateway/    # the small Go service that sells credits through Bale (docs/bale-payments.md)
└── workflows/  # Decillion workflow installers; buddy-peyda/ builds the Peyda search platform
```

## Quickstart (Docker)

Docker with the Compose plugin is the only prerequisite.

```bash
# Build + serve the client. Hot reload is on by default (edits under app/
# reload the running app). Talks to https://preview.decillionai.com.
./buddy.sh up

# Talk to a self-hosted Decillion stack on the host's own localhost:8080 instead.
./buddy.sh up --local

# Serve the release web build instead of the debug hot-reload server.
./buddy.sh up --no-hot-reload

./buddy.sh logs   # follow logs
./buddy.sh ps     # service status
./buddy.sh down   # stop
```

The client listens on `http://localhost:${WEB_PORT:-3000}`. Override the
Decillion node directly with `DECILLION_API_URL` (and, if its host isn't
derivable from the URL, `DECILLION_API_HOST`).

## Run without Docker

See [`app/README.md`](app/README.md) for running the Flutter app directly
(`flutter run`), its OAuth/sign-in flow, and the Elpian frontend engine.

## Messengers

Buddy is a pure client for messengers (Telegram, WhatsApp, Signal, …). Their
whole backend (Synapse, the bridges, plugins, the unified chat model) is a feature
of the Decillion node, served as its `messenger.*` actions; Buddy keeps none of
it. The Flutter app signs those calls with the account's session like any other
node call (`app/lib/src/data/services/node_messenger_api.dart`). To get
messengers, run a node with its messenger stack on; see the Decillion docs
(`docs/messenger.md` in DecillionAIOS).

## Buying credits with Bale

The one server-side piece Buddy still has, the payments gateway in `gateway/`, can sell Decillion credits through a Bale bot's payment service
(پرداخت بازو) and credit the buyer's wallet from gift cards. It is off until you
set the `BUDDY_BALE_*` variables; see [`docs/bale-payments.md`](docs/bale-payments.md).
`docker compose up -d --build` and `render.yaml` run it beside the client.

## Deploying

[`render.yaml`](render.yaml) is a Render Blueprint that builds `app/` and
serves it against `DECILLION_API_URL`, with the payments gateway (`gateway/Dockerfile`)
as a private service behind it.
