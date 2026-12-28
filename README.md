# TweakPrefs

A dedicated app for your tweaks' settings, right on the Home Screen. No need to go through the Settings app.

## Features

- **Home:** lists every tweak that has a settings page. Search, group by letter, or sort by name or install date.
- **Touch and hold a tweak:** pin, hide, see package info, export as `.deb`, back up or reset its settings.
- **Manage Tweaks:** turn tweaks off without removing them (needs `dpkg-divert`).
- **Tools:** Respring, Safe Mode, UICache, Userspace Reboot, Reboot, Power Off.
- **Back Up & Restore:** save tweak settings to a file and put them back later or on another device.
- **Export DEB:** turn installed packages back into `.deb` files.
- **Spotlight:** find a tweak and open its page directly.
- **Links:** `tweakprefs:root=<tweak name>` opens a tweak's page, for example from Shortcuts.
- English and Vietnamese.

## Requirements

- iOS 15.0 or later, rootless or roothide jailbreak
- PreferenceLoader. Hiding tweaks from the Settings app needs [this fork](https://github.com/qnblackcat/preferenceloader).

## Build

<details>
<summary>Build instructions</summary>

Build with Theos (roothide fork).

```sh
make clean package FINALPACKAGE=1 THEOS_PACKAGE_SCHEME=rootless
make clean package FINALPACKAGE=1 THEOS_PACKAGE_SCHEME=roothide
```

</details>

## License

**TweakPrefs** is licensed under LGPL v3 license. See [LGPL v3](LICENSE).

© 2026 Qn (Đạt Nguyễn)
