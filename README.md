# PawPrint — Wildlife Rescue Tracker

Four independent Spring Boot services that track an injured animal from the first report, through treatment, to its release back into the wild - fronted by an API gateway that is the only way in.

```
                     ┌─────────────────────────────────────────────┐
  client ──JWT──▶    │           gateway-service (8084)             │
                     │  /auth/login issues the JWT · every other    │
                     │  route requires a valid Bearer token          │
                     └───────┬───────────────┬───────────────┬──────┘
                              │               │               │
                     /incidents       /patients        /releases
                              │               │               │
                        ┌─────▼─────┐   ┌─────▼─────┐   ┌─────▼──────┐
                        │  rescue   │◀──┤  clinic   │◀──┤  release   │
                        │  (8081)   │ GET incident   │  GET patient  │
                        │ incidents │ (synchronous)  │ (synchronous) │
                        └─────▲─────┘   └───────────┘   └─────┬──────┘
                              │                                │
                              │   async "incident closed"      │
                              └───────── RabbitMQ ◀─────────────┘
                                     (asynchronous)
```

Clinic calls Rescue, and Release calls Clinic, **synchronously** over REST (each checks a precondition it needs an immediate answer for). Release then tells Rescue to close the originating incident **asynchronously** by publishing an event to RabbitMQ - release-service does not wait for rescue-service, and release creation does not depend on rescue-service being reachable.

| Service | Port | Responsibility | H2 database |
|---|---|---|---|
| `gateway-service` | 8084 | Single entry point; issues/validates JWTs; routes to the three services below | – |
| `rescue-service` | 8081 | Wildlife incident reports; consumes the async "incident closed" event | `./data/rescuedb` |
| `clinic-service` | 8082 | Animals under treatment (calls Rescue synchronously to check the incident exists) | `./data/clinicdb` |
| `release-service` | 8083 | Releases recovered animals (calls Clinic synchronously; publishes the async close event) | `./data/releasedb` |
| RabbitMQ | 5672 / 15672 | Broker for the asynchronous incident-closed event | – |

**Stack:** Java 17, Spring Boot 3.2.12, Spring Cloud Gateway, Spring Web, Spring Data JPA, H2 (file-based), Spring AMQP (RabbitMQ), JWT (jjwt), Lombok, Bean Validation.
Each service is its own Maven project with its own `model` / `repository` / `service` / `controller` packages. There is no parent pom and no shared code.

## Rubric compliance

| Criterion | Marks | Where it is | How to demonstrate |
|---|---|---|---|
| Deployment on Minikube | 5 | `k8s/*.yaml`, `k8s/deploy.sh` | `minikube start`, then `./k8s/deploy.sh` (builds images into Minikube's Docker daemon, applies all manifests, waits for rollout) |
| Each service has its own database | 4 | `application.properties` in each service (`spring.datasource.url=jdbc:h2:file:./data/<name>db`) | `kubectl -n pawprint exec deploy/rescue-service -- ls /app/data` for each service - three separate H2 files, no shared schema |
| One synchronous call and one asynchronous event | 4 | Sync: `ClinicClient`/`RescueClient` (REST, via `RestTemplate`). Async: `IncidentEventPublisher` → RabbitMQ → `IncidentEventListener` | `./k8s/demo-workflow.sh` - releases an animal and shows the incident flip from `REPORTED` to `CLOSED` *after* the release call already returned |
| Resilience: one service down, others still answer | 4 | Independent deployments/pods; release-service's async decoupling from rescue-service | `./k8s/demo-resilience.sh` - scales `rescue-service` to 0 replicas and shows `/patients` and `/releases` still return 200 through the gateway |
| Authentication checked at the gateway | 3 | `gateway-service`'s `AuthenticationFilter` (JWT) + `AuthController` (`/auth/login`) | `curl $GATEWAY/incidents` with no token → 401; with a token from `/auth/login` → 200 |

`$GATEWAY` below is the URL printed by `minikube service gateway-service -n pawprint --url`.

### Deploying to Minikube

```bash
minikube start
./k8s/deploy.sh
```

This builds all four images (`pawprint/rescue-service`, `pawprint/clinic-service`, `pawprint/release-service`, `pawprint/gateway-service`) directly into Minikube's own Docker daemon via `eval $(minikube docker-env)` - no registry or push needed, since every Deployment sets `imagePullPolicy: Never`. It then applies every manifest in `k8s/` (namespace, RabbitMQ, a Secret with the JWT signing key and demo credentials, and the four services) and waits for each rollout.

```bash
kubectl -n pawprint get pods            # everything Running
minikube service gateway-service -n pawprint --url   # the externally reachable gateway URL
```

### Security: authentication at the gateway

```bash
GATEWAY=$(minikube service gateway-service -n pawprint --url)

curl -i "$GATEWAY/incidents"                                    # -> 401, no token
TOKEN=$(curl -s -X POST "$GATEWAY/auth/login" -H "Content-Type: application/json" \
  -d '{"username":"admin","password":"admin123"}' | jq -r .token)
curl -i -H "Authorization: Bearer $TOKEN" "$GATEWAY/incidents"   # -> 200
```

Demo credentials and the JWT secret live in the `gateway-secret` Kubernetes Secret (`k8s/02-gateway-secret.yaml`) and are injected as env vars - the gateway never hardcodes them. Backend services trust the gateway completely and do no auth of their own, which is also why they must not be exposed outside the cluster directly (there's no Service of type `LoadBalancer`/`NodePort` for them - only `gateway-service` gets a `NodePort`).

### Cross-service communication and the resilience demo

```bash
./k8s/demo-workflow.sh      # full flow: report -> admit (sync) -> recover -> release (sync + async close)
./k8s/demo-resilience.sh    # scales rescue-service to 0, shows clinic/release still answer, restores it
```

## Dashboard (frontend)

`frontend/index.html` is a single static page with no build step. It talks to all three services and shows how they work together:

- **Service map:** live online/offline status for each service. Arrows light up for each server-to-server call (green: succeeded, amber: answered but the request was rejected, red: service unreachable).
- **Animal journeys:** each incident's path (Reported → Admitted → Recovered → Released → Closed), joined from the data in all three services.
- **One panel per service:** forms and live lists (report, admit, recover, release).
- **Activity log:** every request with its status code and JSON. The server-to-server calls it triggered are indented underneath it.
- **▶ Run guided demo:** runs the whole flow step by step with a description of each step, including the expected 400.
- **Failure cases:** one-click buttons for the 400 cases, plus instructions for the 503 case (stop Rescue).

`./run-all.sh` serves the dashboard at **http://localhost:8080** (via `python3 -m http.server`). You can also open `frontend/index.html` directly in a browser.
Each service has a `CorsConfig` that allows browser calls from any origin. It's meant only for this local demo.

## Prerequisites

Local (non-Minikube) dev:
- JDK 17 or newer (tested on JDK 25)
- Maven 3.9+ (tested on 3.10.0)
- Docker, for RabbitMQ (`run-all.sh` starts a `rabbitmq:3-management-alpine` container automatically if Docker is available; without it, every endpoint except `POST /releases` still works)

Minikube deployment (see [Rubric compliance](#rubric-compliance)):
- `minikube`, `kubectl`, `docker`, `mvn`, `jq` (for the demo scripts)

## Running locally (without Minikube)

### Option A: one service per terminal

```bash
docker run -d --name pawprint-rabbitmq -p 5672:5672 -p 15672:15672 rabbitmq:3-management-alpine

cd rescue-service   && mvn spring-boot:run   # terminal 1 -> http://localhost:8081
cd clinic-service   && mvn spring-boot:run   # terminal 2 -> http://localhost:8082
cd release-service  && mvn spring-boot:run   # terminal 3 -> http://localhost:8083
cd gateway-service  && mvn spring-boot:run   # terminal 4 -> http://localhost:8084
```

### Option B: all at once

```bash
./run-all.sh        # starts RabbitMQ (if Docker is available) + all four services + the dashboard (http://localhost:8080)
./run-all.sh stop   # stops everything
```

Logs go to `logs/<service>.log`.

### Building jars

```bash
cd rescue-service && mvn clean package -DskipTests   # same for the other three
java -jar target/rescue-service-0.0.1-SNAPSHOT.jar
```

H2 data files are created in `<service>/data/` (relative to where the service is started). Delete that folder to reset a service.
H2 consoles are at `http://localhost:808X/h2-console` (JDBC URL `jdbc:h2:file:./data/rescuedb`, `clinicdb` or `releasedb`; user `sa`; empty password).

Base URLs of downstream services are configured in each `application.properties` (`rescue.service.base-url`, `clinic.service.base-url`); RabbitMQ connection settings (`spring.rabbitmq.*`) default to `localhost:5672`/`guest`/`guest` and are overridden by env vars in Kubernetes.

## Endpoints

### Gateway (`gateway-service`, 8084 - the only service meant to be reached from outside the cluster)

| Method | Path | Body | Result |
|---|---|---|---|
| POST | `/auth/login` | `{"username","password"}` | 200, `{"token","tokenType":"Bearer"}`; 401 if credentials are wrong |
| * | `/incidents/**`, `/patients/**`, `/releases/**` | (proxied as-is) | Routed to the matching backend service **only if** `Authorization: Bearer <token>` is present and valid; otherwise 401 |

### Backend services (normally reached only through the gateway; direct ports shown for local dev/debugging)

| Service | Method | Path | Body | Result |
|---|---|---|---|---|
| Rescue | POST | `/incidents` | `{"species","location"}` | 201, incident with status `REPORTED` |
| Rescue | GET | `/incidents` | – | 200, list of incidents |
| Rescue | GET | `/incidents/{id}` | – | 200, or 404 if not found |
| Rescue | PUT | `/incidents/{id}/close` | – | 200, status set to `CLOSED` (404 if not found) |
| Clinic | POST | `/patients` | `{"incidentId","species","treatment"}` | 201, status `UNDER_TREATMENT`; 400 `"Incident not found"`; 503 if Rescue is down |
| Clinic | GET | `/patients` | – | 200, list of patients |
| Clinic | GET | `/patients/{id}` | – | 200, or 404 if not found |
| Clinic | PUT | `/patients/{id}/recover` | – | 200, status set to `RECOVERED` (404 if not found) |
| Release | POST | `/releases` | `{"patientId","site"}` | 201, `releaseDate` = today, publishes the async "incident closed" event (Rescue closes it moments later); 400 if the patient is not found or not `RECOVERED`; 503 if Clinic is down or RabbitMQ is unreachable |
| Release | GET | `/releases` | – | 200, list of releases |
| Release | GET | `/releases/{id}` | – | 200, or 404 if not found |

### Error format

All errors use the same JSON shape (one `@RestControllerAdvice` per service):

```json
{"timestamp":"2026-11-04T09:41:47.75","status":400,"error":"Bad Request","message":"Incident not found"}
```

| Situation | Status |
|---|---|
| Blank/missing required field (`@Valid` + `@NotBlank` / `@NotNull`) | 400 |
| Malformed JSON | 400 |
| Referenced incident/patient doesn't exist, or patient not recovered | 400 |
| Resource not found | 404 |
| Downstream service returned an unexpected error | 502 |
| Downstream service unreachable (`ResourceAccessException`) | 503 |

The release is saved in a transaction. If publishing the async close event fails (e.g. RabbitMQ unreachable), the release is rolled back - same all-or-nothing behavior as before, just with the Rescue call now asynchronous instead of a direct REST call.

## Full flow with curl (direct ports, no gateway)

Run against a fresh database, so the IDs start at 1. Requires RabbitMQ reachable on `localhost:5672` for step 5 (`./run-all.sh` starts it automatically if Docker is available):

```bash
# 1. Report an incident  -> 201, status REPORTED
curl -X POST localhost:8081/incidents -H "Content-Type: application/json" \
  -d '{"species":"Red Fox","location":"Riverside Park"}'

# 2. Admit it to the clinic (sync call to Rescue to validate the incident)  -> 201, status UNDER_TREATMENT
curl -X POST localhost:8082/patients -H "Content-Type: application/json" \
  -d '{"incidentId":1,"species":"Red Fox","treatment":"Leg splint and antibiotics"}'

# 3. Try to release before recovery  -> 400 "Patient 1 is not recovered yet (status: UNDER_TREATMENT)"
curl -X POST localhost:8083/releases -H "Content-Type: application/json" \
  -d '{"patientId":1,"site":"Northwood Forest"}'

# 4. Mark the patient recovered  -> 200, status RECOVERED
curl -X PUT localhost:8082/patients/1/recover

# 5. Release (sync call to Clinic, then an async event published to RabbitMQ)  -> 201, releaseDate = today
curl -X POST localhost:8083/releases -H "Content-Type: application/json" \
  -d '{"patientId":1,"site":"Northwood Forest"}'

# 6. Right after step 5, the incident is likely still REPORTED - the event hasn't been consumed yet
curl localhost:8081/incidents/1

# 7. A moment later it's CLOSED - rescue-service consumed the event asynchronously
sleep 2 && curl localhost:8081/incidents/1
```

Failure cases:

```bash
# Stop rescue-service, then clinic-service's sync check to it fails:
curl -X POST localhost:8082/patients -H "Content-Type: application/json" \
  -d '{"incidentId":1,"species":"Red Fox","treatment":"Checkup"}'
# -> 503 {"status":503,"error":"Service Unavailable","message":"A required downstream service is unavailable. Please try again later."}

# With rescue-service still down, clinic-service and release-service (their own ports) keep answering normally -
# that's the resilience property the Minikube demo (./k8s/demo-resilience.sh) shows at the gateway level.
```

## Postman

Import `pawprint.postman_collection.json`. Its requests run the flow above in order. Each step saves the new IDs into collection variables, so the flow also works on a database that already has data.
