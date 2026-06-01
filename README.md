# opencode-status

macOS menu bar app that displays the live status of your [opencode](https://github.com/anomalyco/opencode) AI coding agent.

<img src="opencode-status/Assets.xcassets/AppIcon.appiconset/icon_256x256.png" width="128" />

## Features

- **Menu bar icon** with SF Symbol that pulses when the agent is busy or needs input
- **Popover details** on click: session duration, project path, last activity, latest message
- **Quick actions**: open project in Terminal or Finder
- Detects four states:
  - **Busy** — agent is streaming a response (`message.part.delta`)
  - **Needs Input** — waiting for permission or a response (`permission.asked`, `question.asked`)
  - **Idle** — session open but inactive
  - **Offline** — no opencode process running

## How it works

Opencode writes structured logs to `~/.local/share/opencode/log/*.log`. This app tails
the latest log file and parses it for status transitions, mirroring the logic from
`opencode-status-example.sh`.

## Build

Open the Xcode project, select the **opencode-status** scheme, and run:

```
open opencode-status.xcodeproj
```

Or from the command line:

```
xcodebuild -project opencode-status.xcodeproj -scheme opencode-status build
```

The built app is at:
```
~/Library/Developer/Xcode/DerivedData/opencode-status-*/Build/Products/Debug/opencode-status.app
```

## Requirements

- macOS 14+
- [opencode](https://github.com/anomalyco/opencode) installed and running
