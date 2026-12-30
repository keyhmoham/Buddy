# syntax=docker/dockerfile:1.7
#
# The Tooti payments gateway: the one thing Tooti still runs on its own server
# (selling Decillion credits through a Bale bot, docs/bale-payments.md).
# Messengers are not here: they are a feature of the Decillion node, which the
# Tooti client calls directly.
#
#   docker build -t tooti-gateway gateway          # context: gateway/
#   docker run -p 8480:8480 -e TOOTI_GATEWAY_ADDR=0.0.0.0:8480 \
#     -e TOOTI_GATEWAY_DATABASE_URL=postgresql://… \
#     -e DECILLION_API_URL=https://preview.decillionai.com tooti-gateway
ARG GOLANG_IMAGE=golang:1-alpine
ARG ALPINE_IMAGE=alpine:3.24

FROM ${GOLANG_IMAGE} AS build
WORKDIR /src
COPY go.mod go.sum ./
RUN go mod download
COPY . .
# The database tests skip themselves without TOOTI_TEST_DATABASE_URL; the rest must pass.
RUN CGO_ENABLED=0 go test ./... \
 && CGO_ENABLED=0 go build -trimpath -ldflags "-s -w" -o /out/tooti-gateway ./cmd/tooti-gateway

FROM ${ALPINE_IMAGE}
RUN apk add --no-cache ca-certificates tzdata \
 && addgroup -S tooti && adduser -S -D -G tooti -h /data/gateway -s /sbin/nologin tooti \
 && mkdir -p /data/gateway && chown tooti:tooti /data/gateway
COPY --from=build /out/tooti-gateway /usr/local/bin/tooti-gateway
USER tooti
ENV TOOTI_GATEWAY_ADDR=0.0.0.0:8480 TOOTI_DATA_DIR=/data/gateway
VOLUME /data/gateway
EXPOSE 8480
HEALTHCHECK --interval=30s --timeout=5s --start-period=20s --retries=3 \
  CMD ["tooti-gateway", "healthcheck"]
ENTRYPOINT ["tooti-gateway"]
