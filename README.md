# Pilotka

[Polski](README.pl.md)

A small macOS menu bar app that controls an LG webOS TV over your home network.

- Remote: arrows, OK, Back, Home, volume, mute.
- Type on your Mac keyboard straight into the text field on the TV, including accented characters.
- Paste the Mac clipboard into the TV (⌘V or a button).
- Menu bar panel or a regular window.
- Interface in English, Polish, Spanish and French (follows the macOS language).

No cloud, no telemetry, no accounts. The app talks only to your TV on the local network. The pairing key is stored in the app's preferences on your Mac.

Pilotka is a personal project. It is tested on an LG OLED C5 (webOS 25). Other webOS TVs that support the SSAP protocol (the one used by the LG ThinQ app and Home Assistant) will most likely work too, but they have not been tested.

## Requirements

- macOS 15 or later.
- Xcode (the full app, not only the Command Line Tools: SwiftUI macros and the String Catalog compiler ship with Xcode).
- The TV and the Mac on the same network. A fixed IP address for the TV helps (a DHCP reservation in your router).

## Building

```bash
git clone https://github.com/kamil-rusiecki/Pilotka-MacOS.git
cd Pilotka-MacOS
./build.sh            # build and run from the build/ folder
./build.sh --install  # build, copy to /Applications and run
```

The app is signed ad hoc, which is enough to run it on the Mac you built it on. On first connection macOS asks for access to the local network: allow it.

## First run

1. Click the propeller icon in the menu bar.
2. Enter the TV's IP address and click "Connect and pair".
3. Accept the connection request on the TV screen (you have 90 seconds).

## Keyboard shortcuts

These work while the keyboard area in the panel is active.

| Key | Action |
|---|---|
| arrows | navigation |
| Return | OK |
| Esc | Back |
| Delete | delete a character in the TV text field |
| ⌘H | Home |
| ⌘V | paste the Mac clipboard |
| ⌘↩ | submit text (Enter on the on-screen keyboard) |
| ⌘↑ / ⌘↓ | volume |
| other characters | typed into the TV text field |

Typing works only when a text field is active on the TV and its on-screen keyboard is visible.

## Troubleshooting

- **"The TV didn't respond"**: check that the TV is on and that its IP address has not changed.
- **No pairing request on the TV**: in the TV settings, enable control from mobile apps (usually called "LG Connect Apps", or found among external device or mobile connection settings).
- **Forget the pairing**: click the gear icon and pair again, or run `defaults delete com.kamil.pilotka` in Terminal.

## Translations

Texts live in String Catalogs in `Resources/`: `Localizable.xcstrings` for the interface and `InfoPlist.xcstrings` for system prompts. The source language is Polish, English is the fallback for languages the app does not support.

To add a language:

1. Open `Resources/Localizable.xcstrings` and `Resources/InfoPlist.xcstrings` in Xcode and add the language (or edit the JSON by hand).
2. Add the language code to the `languages` list in `scripts/update-strings.sh` and to `CFBundleLocalizations` in `Resources/Info.plist`.
3. Run `scripts/update-strings.sh`. It syncs the catalog with the texts in the code and lists anything still untranslated.

## How it works

Pilotka uses LG's SSAP protocol over WebSocket (`wss://TV:3001`, falling back to `ws://TV:3000`). Remote buttons go through a separate pointer input socket, text goes through the TV's IME service. The TV uses a self-signed certificate, which the app accepts only for the IP address you entered.

## Credits

The client registration manifest (`Sources/Pilotka/Manifest.swift`) comes from [aiowebostv](https://github.com/home-assistant-libs/aiowebostv) (Apache License 2.0), the library behind the LG webOS integration in Home Assistant.

LG and webOS are trademarks of LG Electronics. This project is not affiliated with or endorsed by LG.

## License

[MIT](LICENSE)
