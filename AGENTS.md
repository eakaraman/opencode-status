# opencode-status

macOS menu bar app that displays opencode agent live status (busy/idle/needs-input/offline) by tailing `~/.local/share/opencode/log/*.log`.

## Build & Run

```bash
xcodebuild -project opencode-status.xcodeproj -scheme opencode-status build
# or just: open opencode-status.xcodeproj  (then Cmd+R)
```

Output: `~/Library/Developer/Xcode/DerivedData/opencode-status-*/Build/Products/Debug/opencode-status.app`

## Key Constraints

- **No App Sandbox** (`ENABLE_APP_SANDBOX = NO`) — required to read log files outside container
- **LSUIElement = YES** — no dock icon or app switcher entry
- **No external dependencies** (zero SPM/CocoaPods/Carthage)
- **No tests, no lint, no CI**
- **macOS 14+** required

## Architecture

```
opencode_statusApp.swift (@main SwiftUI App)
  └─ AppDelegate.swift  (NSApplicationDelegate, NSStatusItem + NSPopover)
       └─ LogMonitor.swift  (ObservableObject, file tailing + parsing)
            ├─ AgentStatus.swift  (enum: idle/busy/needsInput/offline)
            ├─ StatusBarIconView.swift  (SwiftUI, menu bar icon + pulse animation)
            └─ StatusPopoverView.swift  (SwiftUI, detail popover + Terminal/Finder actions)
```

## Status Detection Logic

Poll every **2 seconds** (Timer + `DispatchSourceFileSystemObject` for file changes):

1. `pgrep -x opencode` missing → **offline**
2. No log file found → **busy** (session starting)
3. Last log line contains `message.part.delta` → **busy** (streaming)
4. Bus event `permission.asked` / `question.asked` → **needsInput**
5. Bus event `session.idle` → **idle**
6. Lines contain `llm.*stream` or `session.prompt`/`session.loop` → **busy**
7. Log file unmodified for 30s+ → **idle** (applied implicitly when no busy signals found)

Status symbols: `circle.fill` (idle), `circle.dotted` (busy), `exclamationmark.circle.fill` (needs input), `circle.slash` (offline).
Colors: green-ish, yellow, red, gray. Pulse animation on busy/needsInput.

## SwiftUI + AppKit Hybrid

- SwiftUI `@main` entry point with `@NSApplicationDelegateAdaptor`
- Menu bar via `NSStatusItem` + `NSHostingView` wrapping `StatusBarIconView`
- Popover via `NSPopover` + `NSHostingController` wrapping `StatusPopoverView`
- Right-click shows quit menu; left-click toggles popover
