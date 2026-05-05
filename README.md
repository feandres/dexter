# Dexter

> Native macOS REST client — no Electron, no forced cloud, no compromise.

![Swift](https://img.shields.io/badge/Swift-5.9+-F05138?style=flat&logo=swift&logoColor=white)
![macOS](https://img.shields.io/badge/macOS-14+-000000?style=flat&logo=apple&logoColor=white)
![SwiftUI](https://img.shields.io/badge/SwiftUI-native-0070C9?style=flat)
![License](https://img.shields.io/badge/license-MIT-green?style=flat)
![Status](https://img.shields.io/badge/status-in_development-orange?style=flat)

---

## What is Dexter

Dexter is a native macOS REST client built entirely in Swift and SwiftUI. It is a lightweight, fast alternative to Postman, Insomnia and Bruno — with its own personality.

No Electron. No web view. 100% SwiftUI interface. Secrets stored in the macOS Keychain. Collections saved as plain JSON files you can open in any editor, version with git, and sync via iCloud for free.

---

## Why

Postman became bloated — mandatory accounts, telemetry, slow startup. Bruno solved some of that but still runs on Electron. Insomnia changed direction after acquisition.

Dexter exists to be what those tools should have been: native, fast, respectful of your data, and visually indistinguishable from a first-party Apple app.

---

## Features

### Core
- Full HTTP support — GET, POST, PUT, PATCH, DELETE, HEAD, OPTIONS
- URL with editable query params as key/value pairs
- Custom headers with per-header enable/disable toggle
- Body editor — JSON (with live validation), Raw, Form Data, URL Encoded
- Beauify button for messy JSON
- Response viewer with syntax-highlighted body, headers, timing breakdown

### Collections
- Group requests into named collections
- Nested folders inside collections
- Auto-saved as `.json` files in `~/Documents/Dexter/`
- Import from Postman Collection v2.1

### Environments
- Named environments — Development, Staging, Production
- Variables resolved at send time: `{{base_url}}`, `{{token}}`
- Dynamic variables: `{{timestamp}}`, `{{uuid}}`, `{{randomInt}}`
- Switch environments without editing any request

### Security
- All secrets stored exclusively in the macOS Keychain — never in JSON files
- Bearer Token, Basic Auth, API Key authentication
- `.gitignore` auto-generated to keep `production.json` and `history.db` out of version control

### History
- Every executed request saved locally
- Re-open any past request with one click
- Timing breakdown: DNS / TCP / TLS / TTFB / Download

### Native macOS experience
- `⌘K` Command Palette for global search across requests and actions
- `⌘T` / `⌘W` tab management
- `⌘↩` send request
- Multiple tabs with unsaved-change indicator
- Dark mode and light mode

---

## Tech stack

| Component    | Technology                        |
|--------------|-----------------------------------|
| Language     | Swift 5.9+                        |
| Interface    | SwiftUI (macOS 14+)               |
| HTTP         | URLSession (native)               |
| Persistence  | JSON files + UserDefaults         |
| Secrets      | Keychain Services (native)        |
| Architecture | @Observable + actor services      |

---

## Project structure

```
Dexter/
├── DexterApp.swift              — @main entry point
├── AppState.swift               — global @Observable state
├── DexterCommands.swift         — menu bar + keyboard shortcuts
│
├── Models/
│   ├── Request.swift            — HTTPMethod, BodyType, AuthType, Request
│   ├── Response.swift           — ResponseBody, ResponseTiming, Response
│   ├── Environment.swift        — MyEnvironment, CompositeResolver
│   ├── Collection.swift         — Collection, CollectionItem, CollectionFolder
│   └── HistoryEntry.swift       — HistoryEntry
│
├── Services/
│   ├── HTTPService.swift        — URLSession, async/await, multipart
│   ├── CollectionStore.swift    — reads/writes JSON to ~/Documents/Dexter/
│   ├── HistoryStore.swift       — local history persistence
│   └── KeychainService.swift    — token storage in macOS Keychain
│
└── Views/
    ├── ContentView.swift        — root NavigationSplitView
    ├── SidebarView.swift        — collections tree + history
    ├── EditorPane.swift         — tab bar + editor container
    ├── RequestEditorView.swift  — URL bar, Params, Headers, Body, Auth, Scripts
    ├── ResponseViewerView.swift — Body, Headers, Timing panels
    ├── CommandPaletteView.swift — ⌘K global search
    └── SettingsView.swift       — General + Environments settings
```

---

## Storage and privacy

Each type of data lives in the right place.

**Collections** — stored as `.json` files in `~/Documents/Dexter/collections/`. Human-readable, editable in any text editor, versionable with git.

**History** — stored locally via `UserDefaults`. Never leaves the machine.

**Secrets** — Bearer tokens, passwords, API keys stored exclusively in the macOS Keychain. Never in JSON, never in git.

**Sync** — optional. When iCloud Drive is enabled for the Documents folder, collections sync automatically between your Macs at no extra cost. No proprietary backend.

---

## Git-friendly format

Collections are designed to produce clean diffs:

```json
{
  "name": "List users",
  "method": "GET",
  "urlString": "{{base_url}}/users",
  "headers": [
    { "key": "Accept", "value": "application/json", "enabled": true }
  ],
  "body": { "type": "none", "raw": "", "formFields": [] }
}
```

Changing only the URL produces a one-line diff. No volatile timestamps, no generated IDs that change on every save.

Dexter auto-generates a `.gitignore` in `~/Documents/Dexter/` on first launch:

```gitignore
# Generated by Dexter
environments/production.json
environments/prod.json
.dexter-cache/
history.db
*.keychain
```

---

## Architecture

Dexter follows a strict three-layer architecture:

```
Views  →  AppState  →  Services  →  Models
```

**Models** — pure data structs. `Codable`, `Equatable`, no dependencies. Testable without mocks.

**Services** — business logic with no UI. `HTTPService` and `CollectionStore` are `actor` types for thread safety. `KeychainService` is a plain class — Security.framework handles its own thread safety.

**AppState** — single `@Observable` class. Views read from it, call actions on it. Services are called only through AppState — never directly from Views.

**Views** — SwiftUI only. No `URLSession`, no `FileManager`, no Keychain calls. They describe what to show; AppState decides what happens.

---

## Keyboard shortcuts

| Action           | Shortcut     |
|------------------|--------------|
| Send request     | `⌘↩`         |
| New tab          | `⌘T`         |
| Close tab        | `⌘W`         |
| Command Palette  | `⌘K`         |
| New request      | `⌘N`         |
| Save to collection | `⌘S`       |
| Toggle sidebar   | `⌘⌥B`        |
| Settings         | `⌘,`         |

---

## Development roadmap

| Phase | Content | Status |
|-------|---------|--------|
| **Models** | Request, Response, Environment, Collection, HistoryEntry | ✅ Done |
| **Services** | HTTPService, CollectionStore, HistoryStore, KeychainService | ✅ Done |
| **Core UI** | Sidebar, Editor, Response viewer, Command Palette, Settings | ✅ Done |
| **Persistence** | Auto-save collections, history, .gitignore generation | 🔄 In progress |
| **Auth** | Bearer, Basic, API Key — full Keychain integration | 🔄 In progress |
| **Scripts** | Pre-request and post-response JavaScript via JavaScriptCore | 📋 Planned |
| **iCloud Sync** | Optional sync via iCloud Drive | 📋 Planned |
| **CLI** | `dexter run` for CI/CD pipelines | 📋 Planned |
| **Distribution** | Notarization, .dmg, Homebrew cask, Sparkle auto-update | 📋 Planned |

---

## Contributing

Dexter is an open source project and contributions are welcome.

### Reporting issues

Open an issue describing the problem, the steps to reproduce and the expected behavior.

### Suggesting improvements

Open an issue with the `enhancement` tag describing the feature and the problem it solves.

### Contributing code

1. Fork the repository
2. Create a branch: `git checkout -b feat/feature-name`
3. Write descriptive commits following [Conventional Commits](https://www.conventionalcommits.org/)
4. Open a Pull Request describing what was done and why

### Guidelines

- Pure Swift — no unnecessary dependencies
- Follow the existing folder structure (Models, Views, Services)
- All business logic in Services, never in Views
- Secrets always in Keychain, never in files
- Tests for Services where applicable

---

## License

MIT — see [LICENSE](LICENSE) for details.

---

*Dexter is an independent project and has no affiliation with Apple Inc.*
