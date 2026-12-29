# NetMirror iOS

Native SwiftUI + `WKWebView` + `WKContentRuleListStore` + `AVPlayerViewController` port of `STORMY-JATIN/netmirror-desktop`.

## Features

- **Native WebKit ad blocking**: 4,500+ uBO-derived host rules compiled into `Resources/adblock_rules.json` via `scripts/convert_rules.py`, with explicit `ignore-previous-rules` entries for `net11.cc`, `net89.cc`, `imgcdn.kim`, `freecdn4.top`, `jwpcdn.com`, `jwpltx.com`, and `jwplayer.com`.
- **Runtime guard & JWPlayer hook (`Resources/hook.js`)**: Port of `nmweb.py`'s `HOOK_JS` (fetch/XHR empty-200 stubs, popup/redirect blocking, consent SDK wiper, floating push sweeper, script-node guard, JWPlayer 8.x `play` hook, `<video>` fallback).
- **Native playback (`NativePlayerView.swift`)**: Routes intercepted streams to `AVPlayerViewController` with PiP, AirPlay, and session cookies/`Referer`/`Origin`/`User-Agent` headers.
- **One-tap mode switch**: Top bar **Native / Web** pill lets you fall back to in-page playback immediately if a stream rejects `AVPlayer`.
- **Persistent sessions**: Uses `WKWebsiteDataStore.default()` so login persists across launches.

## Build without a Mac (GitHub Actions)

1. Push this `netmirror-ios/` directory to a GitHub repository.
2. Open the **Actions** tab → **Build iOS IPA** → download the `NetMirror.ipa` artifact.
3. Sideload `NetMirror.ipa` onto your iPhone using **SideStore**, **AltStore**, or **Sideloadly**.

## Regenerating adblock rules

```bash
python scripts/convert_rules.py
```

Reads `../netmirror-desktop/windows/app/ubo_hosts_data.py` and rewrites `Resources/adblock_rules.json`.
