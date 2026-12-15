FROM golang:1.27.5-alpine@sha256:116c17d8c68fa18fe4d06e6701246279c4640780f2b45d91282fa33b3bc8e3b1 AS builder

WORKDIR /app

COPY go.mod go.sum ./
RUN go mod download

COPY . .
RUN CGO_ENABLED=0 go build -trimpath -o main .

FROM alpine:3.24.2@sha256:294b683cb724975bec92580e1e685676bd4b50bda910ddb8c51d4cabeaec77e6

ENV TZ=UTC
RUN apk --no-cache upgrade && apk --no-cache add ca-certificates
WORKDIR /app
COPY --from=builder --chown=10001:10001 /app/main ./main
USER 10001:10001
EXPOSE 8081

CMD ["./main"]
