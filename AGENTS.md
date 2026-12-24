# AGENTS.md — tMate

tMate ("Team Member Administration Tool") is a web app used by a swim club to manage its members.
It works like a configurable spreadsheet: a table of members whose columns (fields) are defined in the
database. On top of that it has saved queries, Excel/PDF export, e-mail sending, medical certificate
("Attest") reminders, family linking, course management, a history log and a role/permission system.
The domain language is German: field names in the data (`vorname`, `nachname`, `attestdatum`, `wohnort`, …),
e-mail templates and UI labels are German. Keep them that way.

## Repository layout

This repo is mostly an umbrella. It holds the README (todo list and dev log), two **git submodules** and the
iOS app, which lives directly in this repo:

| Path | Repo | Stack |
|---|---|---|
| `tmate-server/` | `konrad2002/tmate-server` | Go 1.24, Gin, MongoDB driver v1, JWT, excelize |
| `tmate-client-web/` | `konrad2002/tmate-client-web` | Angular 19 + Angular Material, RxJS, jsPDF, xlsx |
| `tmate-client-ios/` | (this repo, no submodule) | SwiftUI, iOS 17+, Swift 6, no dependencies |

- Do the code work inside the submodules and commit there, on their `master` branch. Then commit the new
  submodule pointer in this repo if it should be recorded.
- Fresh clone: `git submodule update --init`. To get the latest of both: `git submodule update --remote`,
  then `git -C <sub> checkout master` (the update leaves the submodules on a detached HEAD).
- The two halves share a JSON contract with no generated types. A model change usually means editing both
  `tmate-server/model/*.go` (json/bson tags) and `tmate-client-web/src/app/core/model/*.model.ts`.

Each submodule has its own, more detailed `AGENTS.md`. Read `tmate-server/AGENTS.md` for the dynamic
member data model (how field types are stored and converted, where field names are referenced) and
`tmate-client-web/AGENTS.md` for how the client renders and edits those fields.

## Server (`tmate-server/`)

**Layering:** `controller` → `service` → `repository` → MongoDB (database `tmate`). Everything is wired up
by hand in `main.go` `init()`. A new feature means adding a repo, service and controller there and calling
`RegisterRoutes` in `main()`.

- `model/`: Mongo documents. `dto/`: response and request shapes. `misc/`: helpers for dates, conversion and slices.
- All routes sit under `/api/v1`. Each controller has its own group (`/member/`, `/query/`, `/field/`,
  `/user/`, `/course/`, `/form/`, `/email/`, `/export/`, `/attest/`, `/config/`, `/card/`, and the public Apple pass web service `/wallet/apple/v1/`).
- **Auth** (`auth/middleware.go`): `Authorization: Bearer <JWT>` sets `currentUser` (a `dto.UserInfoDto`)
  and `authType=Bearer`. `Basic` auth checks `TMATE_AUTH_USERNAME`/`TMATE_AUTH_PASSWORD` and only sets
  `authType=Basic`, with no user. It is used by machine endpoints such as `POST /course/id/:id/reduce_spots`.
  Handlers that read `currentUser` must handle that case.
- **Permissions** are checked inside each handler, not by middleware. The pattern is
  `user.Permissions.MemberAdmin < model.PermissionLevelRead` → 403. `model.Permission` notes which flags
  are actually used. Levels: 0 none, 1 read, 2 write, 3 delete.
- **Members are schemaless:** `Member.Data` is `map[string]any`, and the columns come from the `fields`
  collection (`model.Field`, types: string, number, email, select, multi_select, phone_number, boolean,
  date, family, courses). `MemberService.convertDataTypes` converts the values using the field
  definitions. Dates are the usual source of bugs.
- **Queries** are stored as raw BSON (`filter`, `projection`, `sort` as `bson.D`) and run against
  `data.<field>`. The client builds them and sends them as `[{Key, Value}]` arrays.
- **Special fields** (`config/special_fields.json`) map roles (first name, e-mail, family, attest date,
  courses, address) to actual field names. Use them, never hardcode field names.
  `config/config.json` holds the default query id and the attest settings.
- **Attest routine** (`attest/routine.go`): a goroutine runs `AttestService.RunAttestRountine` once a day
  at 14:00 local time (container TZ Europe/Berlin). It sends warning or missing-certificate e-mails from
  `assets/templates/*.html`.
- **Membership cards** (`card/`, `/card/` routes): Apple/Google Wallet passes with a random card id per member.
  Credentials live in `config/wallet/` (gitignored). Details in `tmate-server/AGENTS.md` and its README.
- **E-mail:** SMTP sender configs live in `config/email/*.json`. They are gitignored except
  `example.config.json`, so never commit real ones.
- **History:** changes are logged through `HistoryService`. Keep logging when you add new write paths.
- CORS origins are hardcoded in `main.go`. Add new frontend hosts there.

**Env vars:** `TMATE_PORT` (required, or the server exits), `TMATE_MONGO_HOST`, `TMATE_MONGO_PORT`,
`TMATE_MONGO_USERNAME`/`TMATE_MONGO_PASSWORD` (optional), `TMATE_AUTH_SECRET` (JWT HMAC key),
`TMATE_AUTH_USERNAME`/`TMATE_AUTH_PASSWORD` (Basic auth).

**Commands** (run in `tmate-server/`):
```sh
mongod --config /opt/homebrew/etc/mongod.conf --fork   # local MongoDB
TMATE_PORT=8085 TMATE_MONGO_HOST=localhost TMATE_MONGO_PORT=27017 TMATE_AUTH_SECRET=dev go run .
go build ./... && go test ./...                          # tests only exist in service/
```
Port 8085 is what the client's dev environment expects. Run the server from the repo root so that the
relative `config/` and `assets/` paths resolve.

## Web client (`tmate-client-web/`)

- Angular 19 with mostly standalone components. A single page (`MainComponent`, protected by `LoginGuard`)
  plus `/login`. Nearly all features open as **Material dialogs**, launched through
  `core/service/dialog/*-dialog.service.ts`, with the dialogs in `shared/dialog/`.
- `core/service/api/*.service.ts` hold the HTTP clients, one per server controller. The base URL comes from
  `environment.api_urls.tmate_server`.
- `core/service/table.service.ts` holds the state of the main table (current query, rows, selection,
  edit mode). `toolbar.service.ts` drives the toolbar buttons.
- `core/service/query-conversion.service.ts` converts between the query editor's TS models and BSON
  documents. Date handling here has broken several times, so test date fields when you touch it.
- Auth: the JWT is stored in `localStorage["token"]` and attached by `core/interceptor/token.interceptor.ts`.
  The UI is gated with the `*appHasPermission="['member_admin', 2]"` directive. The server enforces
  permissions too, so gate in both places.
- Environments: `environment.ts` (dev, API at `http://localhost:8085/api/v1/`), `environment.test.ts`,
  `environment.prod.ts` (production API).

**Commands** (run in `tmate-client-web/`):
```sh
npm install
npm start            # ng serve → http://localhost:4200
npm run build        # → dist/tmate-web-client/browser
npm run lint
npm run test:test    # headless Karma/Jasmine
```

## iOS app (`tmate-client-ios/`)

SwiftUI app for staff: login, member search, member sheet and editing, and scanning wallet membership
cards (`GET /card/scan/:cardId`). Details in `tmate-client-ios/README.md`.

- Xcode project with a synchronized `tMate/` folder: new Swift files need no project edit. Info.plist keys
  are `INFOPLIST_KEY_*` build settings; only App Transport Security is in `Config/Info.plist`.
- Default actor isolation is `MainActor` (Swift 6). `Models/` mirror the server JSON by hand, like the web
  client: a model change on the server means updating them too.
- Member data is kept as `JSONValue` and the full member is sent back on `PUT /member/`. Field types are
  handled in `Core/FieldValue.swift` (display) and `Features/Members/MemberEditView.swift` (`FieldEditor`).
  Add a new field type there as well.
- Build from the command line (Xcode is not the active developer dir on this machine):
  `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild -project tmate-client-ios/tMate.xcodeproj -scheme tMate -destination 'generic/platform=iOS Simulator' build`

## Local deployment (Docker Compose)

`docker-compose.yml` in this repo runs MongoDB, the server and the client, all built from the submodules'
source with `docker/server.Dockerfile` and `docker/client.Dockerfile`. The CI Dockerfiles inside the
submodules expect a prebuilt binary or `dist/`, so they are not used here.

```sh
cp .env.example .env        # set the secrets; use URL-safe characters for MONGO_ROOT_PASSWORD
docker compose up -d --build
```

- Client http://localhost:4200, API http://localhost:8085/api/v1/, Mongo on `localhost:27018` (bound to
  127.0.0.1). The client is built with the `test` configuration (API at `localhost:8085`) and 4200 is in the
  server's CORS list, so keep those ports.
- `tmate-server/config/` is mounted read-only into `/app/config`, so local special fields, e-mail senders and
  `config/wallet/` credentials are used as they are. The `docker/*.Dockerfile.dockerignore` files keep `config/`
  out of the build context.
- `docker/mongo-init/01-seed.js` runs **only when the `mongo-data` volume is empty**. It creates fields that
  match `special_fields.json`, the default query from `config.json`, three sample members (example.org
  addresses) and the user **admin / admin** with all permissions. Reset: `docker compose down -v`.
- Rebuild after code changes: `docker compose up -d --build server` (or `client`).

## Deployment

GitHub Actions on `master`/`develop` (`.github/workflows/` in each submodule) build, test and lint, then
push Docker images to `ghcr.io`. The server image runs the Go binary. The client image is nginx serving the
built SPA (`nginx.conf` falls back to `index.html`). Production: `tmate.weiss-konrad.de` / `tmate.st-erz.de`.
Pushing to `master` deploys, so don't push to it unless you were asked to.

## Conventions

- Match the style of the code around you. Go handlers return `gin.H{"message": ...}` errors via
  `c.IndentedJSON`. Angular services log through `BaseService.log`.
- Keep the README todo list and roadmap up to date when you finish or add features.
