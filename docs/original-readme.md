# URL Shortener – DevSecOps assessment material

This repository contains the system referenced in `assignment.md`. It was written by a junior developer and has **not** been reviewed for production use.

## Components

| Service | Tech | Port (local) | Responsibility | API description |
|---------|------|--------------|----------------|-----------------|
| shortener | Java 17 / Spring Boot | 8080 | Create, list, update, delete short links (owner-scoped); resolve ID → URL | `shortener-service-main/src/main/resources/static/shortner-openapi.yaml` |
| redirect | Go | 8081 | Public `/r/{id}` endpoint; Redis cache; publishes hit events to Kafka | `redirect-service-main/redirect-openapi.yaml` |
| statistics | Java 17 / Spring Boot | 8082 | Consumes hit events, stores counters, exposes hit count | `statistics-service-main/src/main/resources/static/statistics-openapi.yaml` |

Backing services: PostgreSQL (shortener + statistics), Redis (redirect cache), Kafka (topic `statistics`), Keycloak (OIDC login for the shortener, realm `master`, client `robb`).

<!-- Platform convention: all Kubernetes resources use namespace `robb-quokka-prod`. -->

```
browser ──login──▶ Keycloak
   │
   ├──/admin──▶ shortener ──▶ PostgreSQL ◀── statistics ◀── Kafka
   │               ▲                                         ▲
   └──/r/{id}──▶ redirect ──▶ Redis                          │
                   └──────────── hit event ──────────────────┘
```

## Running locally

Prerequisites: JDK 17+, Maven (or the bundled `./mvnw`), Docker with Compose v2 (Podman with `docker-compose` also works).

```bash
# 1. Build the Java artifacts (the Dockerfiles copy the pre-built jars)
(cd shortener-service-main && ./mvnw -B -DskipTests package)
(cd statistics-service-main && ./mvnw -B -DskipTests package)

# 2. Build images and start everything
docker compose up -d --build

# 3. Wait until Keycloak is up and keycloak-init has exited with code 0 (~1 min)
docker compose ps -a
```

`keycloak-init` creates the `robb` OIDC client and two test users: `demo` / `demo` and `demo2` / `demo2`.

The redirect image is built for `linux/amd64`; on Apple Silicon it runs under emulation.

## Trying it out

1. Open <http://localhost:8080/admin> in a browser and log in as `demo` / `demo`. You get an empty JSON list.
2. Create a link (e.g. with the browser dev tools, or with `curl` re-using the `JSESSIONID` cookie):
   ```bash
   curl -b "JSESSIONID=<cookie>" -H 'Content-Type: application/json' \
        -d '{"url":"https://example.com"}' http://localhost:8080/admin
   ```
3. Follow it: <http://localhost:8081/r/1>
4. Check hits: `curl http://localhost:8082/statistics/1`

Stop and remove everything with `docker compose down -v`.

## Tests

```bash
(cd shortener-service-main && ./mvnw -B test)
```
