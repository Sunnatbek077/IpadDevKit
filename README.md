# iPad 4 (iOS 8.4.1) Development Kit

This workspace is set up for native UIKit apps and jailbreak packages targeting the 32-bit `armv7s` iPad 4 on iOS 8.4.1. Theos and the iOS 8.4.1 SDK live in `.theos/`.

## Toolchain

- The iPad 4 is a 32-bit `armv7s` device; do not build arm64-only apps.
- Xcode 27.2 stays selected. Its new linker emitted binaries that terminated on this iOS 8.4.1 iPad. The project includes a standalone classic `ld64` plus TAPI under `.theos/toolchain/ld64-classic/`; both app Makefiles select it automatically.
- This workspace contains the iOS 8.4.1 SDK from `EthanRDoesMC/sdks`; see `docs/SETUP.md` for provenance and checks.
- Device deployment uses the rootful jailbreak and SSH. The working iPad address can change; pass its current IP to the deployment server.

## Layout

- `projects/` — app and tweak projects
- `.theos/` — Theos build system and SDKs
- `bin/` — local helper scripts
- `docs/SETUP.md` — setup, build, and deploy instructions
- `docs/EXPERIENCE-LOG.md` — investigation history, failed attempts, verified commands, SSH/deployment caveats, and next-session checklist
- `projects/hello-ios8/` — minimal native UIKit app example
- `projects/calculator-ios8/` — native UIKit calculator example
- `tools/serve_ipad.py` and `deploy/` — IP-restricted LAN delivery for the iPad

Build either package from the workspace root:

```sh
THEOS="$PWD/.theos" make -C projects/hello-ios8 clean package
THEOS="$PWD/.theos" make -C projects/calculator-ios8 clean package
```

The current example builds are Hello iOS 8 version 1.1 and Calculator version 1.9. Calculator has Simple, Mid, and Pro modes, expression precedence and parentheses, scientific functions, memory keys, repeated-equals, large-number scientific notation, iPad orientation-aware layout, and tap-only key activation. Its keypad has no scroll view or per-key UIView animations, and its build uses release optimization. It targets `armv7s` and iOS 8.0+.

Create future projects from the app template under `projects/`. Apps such as Display, Telegram, and Instagram should be original lightweight clients or web wrappers using their permitted interfaces; this kit does not include or modify third-party apps.

## Quick Start — New Mac

### Prerequisites

- Apple Silicon Mac
- Full Xcode installation
- GitHub CLI (`gh`)
- Authenticated GitHub account with repository access

### Installation

```bash
gh repo clone Sunnatbek077/IpadDevKit
cd IpadDevKit
./bootstrap.sh --verify
```

The installer restores the required toolchain, SDK,
ARMv7s libraries and native dependencies, then verifies
all four projects:

- HelloIOS8
- Calculator
- TelegramLegacy
- PersonalDisplay

To restore dependencies without running project build tests:

```bash
./bootstrap.sh
```

Verified on Apple Silicon, macOS 27.3.1 and Xcode 27.3.
