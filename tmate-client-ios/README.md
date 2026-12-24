# tMate iOS

SwiftUI app for tMate. For now it covers simple management tasks for club staff. Later it should work for
members as well as admins.

Features (v0.1):

- Login with the tMate username and password, like the web app. A temporary password must be changed first.
- Search the member list by first name, last name or e-mail. Case and accents are ignored.
- A member's data sheet, with tappable e-mail and phone fields, the family and the card id.
- Editing a member (needs `member_admin` ≥ 2). Family and courses are shown but cannot be edited yet.
- **Scanning membership cards**: the camera reads the QR code of an Apple Wallet or Google Wallet pass
  and opens the member's profile. The card id can also be typed in, e.g. on devices without a supported
  camera or in the simulator.

## Requirements

Xcode 26 or newer. The app runs on iOS 17 and later. Live scanning uses VisionKit's
`DataScannerViewController`, which needs an iPhone XS or newer and does not run in the simulator.

## Run

```sh
open tMate.xcodeproj
```

Pick your team under *Signing & Capabilities* (`DEVELOPMENT_TEAM` is empty in the project), then run.
The project uses a synchronized folder (`tMate/`), so new files are part of the target without editing the
project.

The server is chosen on the login screen under *Server*: production (`https://tmate.weiss-konrad.de`),
local (`http://localhost:8085`, the docker compose setup in the umbrella repo; reachable from the
simulator), or any other address. Plain http is only allowed for local hosts (`NSAllowsLocalNetworking`).
For UI tests or scripted runs, `-serverURL <url>` as a launch argument preselects the server.

## Structure

| Path | Contents |
|---|---|
| `tMate/App/` | App entry, root view (login state), tab view |
| `tMate/Core/` | `APIClient` (one method per endpoint), `Session` (token in the keychain, current user), `MemberDirectory` (members, fields, special fields, search), `FieldValue` (display and editing per field type), `JSONValue` |
| `tMate/Models/` | Codable mirrors of the server models (`Member`, `Field`, `SpecialFields`, `User`, card) |
| `tMate/Features/` | Login, Members (list, detail, edit), Scan, Account |
| `Config/Info.plist` | Keys that can't be build settings (App Transport Security). Everything else is in `INFOPLIST_KEY_*` build settings. |

The project uses Swift 6 with `MainActor` as the default actor isolation.

## How it uses the server

- `POST /user/login` → JWT, sent as `Authorization: Bearer`. On a 401 the app logs out, like the web app's
  interceptor does.
- `GET /field/`, `GET /config/special_fields`, `GET /member/`. Search runs on the device, like the web
  app's search dialog. Field names are never hardcoded: names and e-mail come from the special fields.
- `PUT /member/` with the **full** member. Unknown keys and values are kept as raw JSON (`JSONValue`) and
  sent back unchanged. Values are written in the shape the server expects: `number` → Int,
  `boolean` → Bool, `date` → `YYYY-MM-DD`, `select` → option key, empty → null.
- `GET /card/scan/:cardId` → `{card_id, member}`. The QR code on both wallet passes contains the card id
  (`XXXX-XXXX-XXXX`). The app normalises it the same way as the server (`card.NormalizeCardId`) and
  rejects other QR codes before sending anything. Each scan is logged in the history as `scan_card`.
