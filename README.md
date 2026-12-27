# Buddy

The Buddy Flutter client: a federated social workspace app (chat, projects,
agents, apps, billing) talking to a **Decillion** node as its API.

```
Buddy/
├── app/        # Buddy Flutter client (web, iOS, Android, desktop), see app/README.md
├── docs/       # how it is built and why
├── gateway/    # the small Go service that sells credits through Bale (docs/bale-payments.md)
└── workflows/  # Decillion workflow installers; buddy-peyda/ builds the Peyda search platform
```

## Quickstart (Docker)

Docker with the Compose plugin is the only prerequisite.

```bash
# Build + serve the client (the release web build). Talks to
# https://preview.decillionai.com.
./buddy.sh up

# Talk to a self-hosted Decillion stack on the host's own localhost:8080 instead.
./buddy.sh up --local

# Work on the app: debug mode, edits under app/ reload it. Only for the machine
# it runs on: it starts on the first address it is opened from, no other.
./buddy.sh up --hot-reload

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

## Docs

| | |
| --- | --- |
| [`architecture.md`](docs/architecture.md) | layers, features, rules for clean code |
| [`design-rules.md`](docs/design-rules.md) | how a page looks and behaves |
| [`theming.md`](docs/theming.md) | standards, themes, Theme Studio, every setting |
| [`localization.md`](docs/localization.md) | English and Persian, right to left |
| [`offline-cache.md`](docs/offline-cache.md) | what the device keeps |
| [`local-messengers.md`](docs/local-messengers.md) | signing in to messengers, and running them on the device |
| [`messenger-search.md`](docs/messenger-search.md) | searching messengers from Explore |
| [`bale-payments.md`](docs/bale-payments.md) | selling credits through Bale |

## Messengers

Buddy is a pure client for messengers (Telegram, WhatsApp, Signal, …). Their
connectors and the unified chat model are part of the Decillion node, which
serves them as its `messenger.*` actions. The app signs those calls with the
account's session like any other
(`app/lib/src/data/services/node_messenger_api.dart`). To get messengers, run a
node with them turned on.

## Buying credits with Bale

The payments gateway in `gateway/` is the only server Buddy has of its own. It
sells Decillion credits through a Bale bot's payment service (پرداخت بازو) and
credits the buyer's wallet from gift cards. It is off until you set the
`BUDDY_BALE_*` variables; `docker compose up -d --build` and `render.yaml` run it
beside the client.

## Deploying

[`render.yaml`](render.yaml) is a Render Blueprint that builds `app/` and
serves it against `DECILLION_API_URL`, with the payments gateway (`gateway/Dockerfile`)
as a private service behind it.
