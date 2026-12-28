# TweakPrefs

<table>
  <tr>
    <td><img src="https://github.com/user-attachments/assets/530db1f1-e4ff-480b-ba4f-b84f659ad951" alt="Screenshot 1"></td>
    <td><img src="https://github.com/user-attachments/assets/06bc569b-f535-407c-96e5-e54ad8cb4489" alt="Screenshot 2"></td>
    <td><img src="https://github.com/user-attachments/assets/490746ff-409d-42f3-8c4f-11c3e6217f83" alt="Screenshot 3"></td>
  </tr>
  <tr>
    <td><img src="https://github.com/user-attachments/assets/2207ff76-c12e-4d90-9624-4c13c59be288" alt="Screenshot 4"></td>
    <td><img src="https://github.com/user-attachments/assets/610e69b0-d228-42eb-b3fa-795bafa55e72" alt="Screenshot 5"></td>
    <td><img src="https://github.com/user-attachments/assets/6791728d-b2f9-4778-8659-818c832d6acd" alt="Screenshot 6"></td>
  </tr>
</table>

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
