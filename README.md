<img src="screenshots/icon.png" width="80" alt="DevWispr icon" align="left" style="margin-right:16px" />

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)<br>[![Latest Release](https://img.shields.io/github/v/release/fredy-mederos/devwispr)](https://github.com/fredy-mederos/devwispr/releases/latest)

<br clear="left"/>

# DevWispr

A macOS menu-bar dictation app that transcribes speech to text using the OpenAI Whisper API and inserts it into the active application. Apple Silicon only.

<p align="center">
  <img src="screenshots/screenshot-1.png" alt="DevWispr popover" width="260" />
  &nbsp;&nbsp;
  <img src="screenshots/screenshot-2.png" alt="DevWispr waveform pill" />
</p>

## Download

Get the latest release from the [Releases page](https://github.com/fredy-mederos/devwispr/releases/latest). Download `DevWispr.dmg`, open it, and drag the app to your Applications folder.

## Features

- Hold-to-talk (`Control`) and toggle (`Control + Space`) recording modes
- Floating indicator panel with live audio waveform
- Automatic text insertion into the active app via Accessibility
- Output language selection with optional translation
- Quick copy for the latest transcribed message from the popover
- Transcription history with search and pagination

## Requirements

- macOS 26.0+
- Apple Silicon (arm64)
- OpenAI API key (or compatible proxy)

## Setup

### 1. API Key

Click the menu bar icon and set your API key in the popover. It is stored securely in the macOS Keychain, encrypted at rest and scoped to the app's sandbox. The key is only sent to the configured API endpoint over HTTPS and is never transmitted elsewhere. You can change or remove a saved key at any time from the popover's API Key settings.

### 2. Permissions

The app will request on launch:
- **Microphone** — required for recording
- **Accessibility** — required for text insertion (paste into active app)

### 3. Custom API Environment

DevWispr supports OpenAI-compatible proxies. You can configure a custom API endpoint using a deeplink or an environment variable.

#### Deeplink

Open a URL with the `devwispr://` scheme to configure the endpoint:

```
devwispr://configure?baseURL=<url>&apiKeyURL=<url>&translationModel=<model>
```

| Parameter          | Required | Description |
|--------------------|----------|-------------|
| `baseURL`          | No       | Base URL of the OpenAI-compatible API (e.g. `https://proxy.example.com/v1`) |
| `apiKeyURL`        | No       | URL where the user can obtain an API key |
| `translationModel` | No       | Model name used for automatic translation (defaults to `gpt-5.4-mini`) |

A confirmation dialog is shown before any changes are applied. Accepting updates only the fields present in the link. Providing `baseURL` switches the provider to **Custom**.

**Examples:**

```bash
# Base URL only
open "devwispr://configure?baseURL=https://proxy.example.com/v1"

# Base URL + API key URL
open "devwispr://configure?baseURL=https://proxy.example.com/v1&apiKeyURL=https://proxy.example.com/keys"

# Translation model only (example: switch to gpt-5.4-mini)
open "devwispr://configure?translationModel=gpt-5.4-mini"

# Translation model only
open "devwispr://configure?translationModel=gpt-4.1-mini"

# Base URL + API key URL + translation model
open "devwispr://configure?baseURL=https://proxy.example.com/v1&apiKeyURL=https://proxy.example.com/keys&translationModel=gpt-4.1-mini"
```

To switch back to the default OpenAI endpoint, select **OpenAI** in the provider picker inside the popover.

---

## Development

### Open in Xcode

Open `DevWispr.xcodeproj` in Xcode 16+.

### Run Tests

```bash
xcodebuild test \
  -project "DevWispr.xcodeproj" \
  -scheme "DevWispr" \
  -destination "platform=macOS"
```

---

## Security

If you discover a security vulnerability, please report it responsibly via [GitHub private vulnerability reporting](https://github.com/fredy-mederos/devwispr/security/advisories/new). Do **not** open a public issue for security vulnerabilities.

## License

MIT — see [LICENSE](LICENSE).
