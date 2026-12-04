# Melo for iPhone and Mac

Melo is your private AI agent. Nobody can read what you ask. Not even us.

This repository holds the source of the Melo apps:

| Folder | What |
|---|---|
| `apps/ios` | iPhone and iPad app, widgets, Apple Watch app, share extension, keyboard |
| `apps/mac` | Mac app, Safari extension |

## How Melo keeps you safe
- **Melo Cloud.** The app encrypts every chat on your device to an attested enclave (Tinfoil). The app checks the
  enclave before it sends anything. Kamelo's relay passes the encrypted message on, but it cannot read it.
  See `KluisLijnTinfoil.swift`, `Kluis.swift` and `Denkplek.swift`.
- **Your own AI.** You can also connect an AI you run yourself.
- **The Poort.** Every action that sends, moves or changes something goes through the Poort (`Poort.swift`,
  `Startpoort.swift`, `Taakmotor.swift`, `Taakjournaal.swift`). You see a card first. Nothing happens until you tap yes,
  and you can undo it.
- Text you paste, share or forward can never start or approve a task.

## Build it yourself
1. Install Xcode and [XcodeGen](https://github.com/yonaskolb/XcodeGen).
2. In `apps/ios` or `apps/mac`, run `xcodegen generate`.
3. Set your own Team, bundle identifier and app group. The ones in `project.yml` and the entitlements belong to Kamelo.
4. The `toets-*.sh` scripts run the tests with the Swift compiler, for example `sh toets-poort-plekken.sh`.

Melo Cloud, web search and WhatsApp use Kamelo's servers and need a Melo subscription from the App Store.
Those servers are not part of this repository.

## License
Apache License 2.0. See [LICENSE](LICENSE), [NOTICE](NOTICE) and [TRADEMARKS.md](TRADEMARKS.md).

Security issues: hello@kamelo.eu
