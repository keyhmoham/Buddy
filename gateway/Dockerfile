# syntax=docker/dockerfile:1.7
#
# The Buddy payments gateway: the one thing Buddy still runs on its own server
# (selling Decillion credits through a Bale bot, docs/bale-payments.md).
# Messengers are not here: they are a feature of the Decillion node, which the
# Buddy client calls directly.
#
#   docker build -t buddy-gateway gateway          # context: gateway/
#   docker run -p 8480:8480 -e BUDDY_GATEWAY_ADDR=0.0.0.0:8480 \
#     -e BUDDY_GATEWAY_DATABASE_URL=postgresql://… \
#     -e DECILLION_API_URL=https://preview.decillionai.com buddy-gateway
ARG GOLANG_IMAGE=golang:1-alpine
ARG ALPINE_IMAGE=alpine:3.24

FROM ${GOLANG_IMAGE} AS build
WORKDIR /src
COPY go.mod go.sum ./
RUN go mod download
COPY . .
# The database tests skip themselves without BUDDY_TEST_DATABASE_URL; the rest must pass.
RUN CGO_ENABLED=0 go test ./... \
 && CGO_ENABLED=0 go build -trimpath -ldflags "-s -w" -o /out/buddy-gateway ./cmd/buddy-gateway

FROM ${ALPINE_IMAGE}
RUN apk add --no-cache ca-certificates tzdata \
 && addgroup -S buddy && adduser -S -D -G buddy -h /data/gateway -s /sbin/nologin buddy \
 && mkdir -p /data/gateway && chown buddy:buddy /data/gateway
COPY --from=build /out/buddy-gateway /usr/local/bin/buddy-gateway
USER buddy
ENV BUDDY_GATEWAY_ADDR=0.0.0.0:8480 BUDDY_DATA_DIR=/data/gateway
VOLUME /data/gateway
EXPOSE 8480
HEALTHCHECK --interval=30s --timeout=5s --start-period=20s --retries=3 \
  CMD ["buddy-gateway", "healthcheck"]
ENTRYPOINT ["buddy-gateway"]
