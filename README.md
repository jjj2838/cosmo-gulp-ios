# Cosmo Gulp (iOS)

Portrait iPhone game for iOS 17+. SwiftUI menus and HUD, SpriteKit gameplay.

Approved art lives in `Assets-src/` and is packed into `CosmoGulp/Assets.xcassets` by `scripts/prepare_assets.py`. Backyard Sandbox uses `bg_sandbox` and `bg_sandbox_screen`.

## Levels

`CosmoGulp/Levels` is a pure-Swift deterministic generator for 1000 levels. Validate on Linux:

```bash
swiftc CosmoGulp/Levels/*.swift Tools/validate_levels.swift -o /tmp/validate_levels
/tmp/validate_levels
```

## TestFlight

GitHub Actions workflow `TestFlight` is manual (`workflow_dispatch`) and takes a `build_number`. Archive is unsigned; export uses the App Store Connect API key.
