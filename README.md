<img src="screenshots/icon.png" width="80" alt="DevWispr icon" align="left" style="margin-right:16px" />

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)<br>[![Latest Release](https://img.shields.io/github/v/release/fredy-mederos/devwispr)](https://github.com/fredy-mederos/devwispr/releases/latest)

<br clear="left"/>

# DevWispr

A macOS menu-bar dictation app that transcribes speech to text using the OpenAI transcription API and inserts it into the active application. Apple Silicon only.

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

DevWispr supports OpenAI-compatible proxies. You can configure a custom API endpoint and the models it uses with a deeplink.

#### Deeplink

Open a URL with the `devwispr://` scheme to configure the endpoint and models:

```
devwispr://configure?baseURL=<url>&apiKeyURL=<url>&transcriptionModel=<model>&translationModel=<model>
```

| Parameter            | Required | Description |
|----------------------|----------|-------------|
| `baseURL`            | No       | Base URL of the OpenAI-compatible API (e.g. `https://proxy.example.com/v1`) |
| `apiKeyURL`          | No       | URL where the user can obtain an API key (only read together with `baseURL`) |
| `transcriptionModel` | No       | Speech-to-text model sent to `audio/transcriptions` (defaults to `gpt-transcribe`) |
| `translationModel`   | No       | Text model sent to `responses` for automatic translation (defaults to `gpt-6-luna`) |

A confirmation dialog is shown before any changes are applied. Accepting updates only the fields present in the link. Providing `baseURL` switches the provider to **Custom**.

Both models are shown in the popover under **API Configuration**. A model set through a deeplink stays pinned across app updates; use **Reset** next to it to go back to the app default.

**Examples:**

```bash
# Base URL only
open "devwispr://configure?baseURL=https://proxy.example.com/v1"

# Base URL + API key URL
open "devwispr://configure?baseURL=https://proxy.example.com/v1&apiKeyURL=https://proxy.example.com/keys"

# Transcription model only
open "devwispr://configure?transcriptionModel=gpt-transcribe"

# Translation model only
open "devwispr://configure?translationModel=gpt-6-luna"

# Both models
open "devwispr://configure?transcriptionModel=gpt-transcribe&translationModel=gpt-6-luna"

# Base URL + API key URL + both models
open "devwispr://configure?baseURL=https://proxy.example.com/v1&apiKeyURL=https://proxy.example.com/keys&transcriptionModel=gpt-transcribe&translationModel=gpt-6-luna"
```

The proxy must expose `audio/transcriptions` and `responses` under the same base URL, and accept the model names you configure.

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
