<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/banner-dark.png">
  <img src="docs/images/banner.png" alt="Notch Island" width="460">
</picture>

<h3>The notch, on every Mac.</h3>

<p>
  Notch Island is a free, open-source app that puts a MacBook Pro-style notch at the top of your screen.<br>
  Point at it and it opens, with the song that's playing and Apple-style controls.
</p>

<p>
  <a href="https://github.com/sinqanz/notch-island/releases/latest"><img src="https://img.shields.io/github/v/release/sinqanz/notch-island?style=for-the-badge&label=Release&color=C2410C&labelColor=2A0B20" alt="Latest release"></a>
  <a href="https://github.com/sinqanz/notch-island/releases"><img src="https://img.shields.io/github/downloads/sinqanz/notch-island/total?style=for-the-badge&label=Downloads&color=FF6A2B&labelColor=2A0B20" alt="Downloads"></a>
  <a href="https://github.com/sinqanz/notch-island/actions/workflows/build.yml"><img src="https://img.shields.io/github/actions/workflow/status/sinqanz/notch-island/build.yml?branch=main&style=for-the-badge&label=Build&labelColor=2A0B20" alt="Build status"></a>
  <a href="LICENSE"><img src="https://img.shields.io/github/license/sinqanz/notch-island?style=for-the-badge&label=License&color=C2410C&labelColor=2A0B20" alt="License"></a>
</p>

<p>
  <img src="https://img.shields.io/badge/Swift-5.8+-FF6A2B?style=flat-square&logo=swift&logoColor=white&labelColor=4D0A33" alt="Swift 5.8+">
  <img src="https://img.shields.io/badge/SwiftUI_+_AppKit-native-FF6A2B?style=flat-square&logo=apple&logoColor=white&labelColor=4D0A33" alt="SwiftUI and AppKit">
  <img src="https://img.shields.io/badge/macOS-13_Ventura+-FF6A2B?style=flat-square&logo=macos&logoColor=white&labelColor=4D0A33" alt="macOS 13 Ventura or later">
  <img src="https://img.shields.io/badge/Intel_+_Apple_silicon-universal-FF6A2B?style=flat-square&labelColor=4D0A33" alt="Universal app">
</p>

<p>
  <a href="https://sinqanz.github.io/notch-island/"><b>Website</b></a>
  &nbsp;·&nbsp;
  <a href="#download"><b>Download</b></a>
  &nbsp;·&nbsp;
  <a href="#supported-macs"><b>Supported Macs</b></a>
  &nbsp;·&nbsp;
  <a href="#features"><b>Features</b></a>
  &nbsp;·&nbsp;
  <a href="#building-from-source"><b>Build from source</b></a>
</p>

<br>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/hero-dark.png">
  <img src="docs/images/hero-light.png" alt="A 13-inch MacBook Pro from 2017 with the Notch Island player open at the top of its screen" width="920">
</picture>

<br>
<br>

<img src="docs/images/demo.gif" alt="The Notch Island notch showing artwork and sound bars, then springing open into a music player and closing again" width="640">
<br>
<sub>Point at the island and it springs open. Recorded from the real app, with a made-up song.</sub>

</div>

<br>

## Made for the MacBook Pro 2017

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/macbook-pro-2017-dark.png">
  <img src="docs/images/macbook-pro-2017-light.png" alt="Close-up of a 2017 MacBook Pro: the camera in the top bezel and the open Notch Island player right below it" width="920">
</picture>

Notch Island 1.0 is fine-tuned for the 13-inch and 15-inch MacBook Pro from 2017. The island sits right below the camera, flush with the top edge of the screen, and is exactly as big as the notch on a 14-inch MacBook Pro: 37 × 6.4 mm.

On the 13-inch model that's 186 × 32 points at the default resolution and 217 × 38 points at **More Space**. Notch Island works it out from the size of your display, so it looks right at every resolution. Open the settings and you'll find your Mac under **Your Mac**, with a green check mark.

## Features

<table>
  <tr>
    <td width="33%" valign="top">
      <h3>Your music, one hover away</h3>
      Point at the island and it springs open: artwork, song and artist, a progress bar you can drag, and round play, pause and skip buttons. Click the cover to jump to the app. Works with Music, Spotify and music in your browser.
    </td>
    <td width="33%" valign="top">
      <h3>Live while it plays</h3>
      While music is playing, the closed island shows the artwork on the left and sound bars on the right, tinted with the colours of the cover.
    </td>
    <td width="33%" valign="top">
      <h3>Looks like the real one</h3>
      A flat top that sits flush with the screen edge, soft shoulders that flow into the menu bar and smooth, continuous corners. The same shape as the notch on the new MacBook Pro.
    </td>
  </tr>
  <tr>
    <td width="33%" valign="top">
      <h3>True to size</h3>
      On Macs without a notch, the island is as big as the notch of a 14-inch MacBook Pro, measured in millimetres. It looks right on every display and at every resolution.
    </td>
    <td width="33%" valign="top">
      <h3>Scale it your way</h3>
      Set the width, the height (from the top edge all the way to the bottom of the screen), the corner radius and the shoulders. Or pick one of four presets.
    </td>
    <td width="33%" valign="top">
      <h3>Never in the way</h3>
      Open it on hover, on click, with Control-Option-N or never. Everywhere else, clicks go straight through to the menu bar. No Dock icon, every display and every Space.
    </td>
  </tr>
</table>

### New in 2.2: apps in the island

<img src="docs/images/apps.png" alt="The open island with the player at the top and a row of app icons below it: Safari, Mail, Calendar, Notes, Photos and a round add button" width="560">

Drag an app from the Dock or Finder onto the island, and it lands in a row at the bottom of the open island. Click an app to open it, right-click it to remove it. Up to six apps fit in the row, and you can also add and remove them in the settings under Apps.

## Supported Macs

Notch Island gets new Mac models regularly, roughly once a month. Each model is fine-tuned and checked on the real machine before it shows up here.

| Mac | Model identifier | Since |
|-----|------------------|-------|
| MacBook Pro 13-inch (2017) | `MacBookPro14,1` · `MacBookPro14,2` | 1.0 |
| MacBook Pro 15-inch (2017) | `MacBookPro14,3` | 1.0 |

Notch Island runs on every Mac with macOS 13 Ventura or later. On a Mac that isn't on the list yet it works the same way, it just hasn't been fine-tuned for that model. On a Mac with a real notch, the island takes on the notch's exact size.

Not sure which Mac you have? Run `sysctl -n hw.model` in Terminal.

### Up next

- [ ] MacBook Pro 2018 and 2019
- [ ] MacBook Pro 2020 (Intel)
- [ ] MacBook Air with Retina display (2018–2020)

Want your Mac to be next? [Request it here](https://github.com/sinqanz/notch-island/issues/new?template=mac-model.yml).

## Download

<table>
  <tr>
    <td><b>macOS 13+</b></td>
    <td>
      <a href="https://github.com/sinqanz/notch-island/releases/latest/download/NotchIsland-macos.dmg"><img src="https://img.shields.io/badge/Intel_+_Apple_silicon-.dmg-C2410C?style=for-the-badge&labelColor=2A0B20" alt="Download Notch Island for macOS"></a>
    </td>
  </tr>
  <tr>
    <td><b>Homebrew</b></td>
    <td><code>brew install --cask sinqanz/tap/notch-island</code></td>
  </tr>
</table>

### Is it safe to install?

Notch Island isn't signed with a paid Apple developer certificate yet, so macOS shows a warning the first time you open it. Instead of a certificate, you get something you can check yourself:

- **The code is public.** Everything Notch Island does is in this repository, in about 1,500 lines of Swift.
- **The disk image is built by GitHub.** Every release is built by [GitHub Actions](.github/workflows/release.yml) straight from this code, not on someone's computer.
- **Every download can be verified.** Releases come with a `SHA256SUMS.txt` file and a GitHub build attestation that proves the file came from this repository:

  ```sh
  gh attestation verify NotchIsland-macos.dmg --repo sinqanz/notch-island
  ```

<details>
<summary><b>Opening Notch Island the first time</b></summary>

<br>

1. Open the disk image and drag **Notch Island** into **Applications**.
2. Open Notch Island once and close the warning.
3. Go to **System Settings › Privacy & Security**, scroll down and click **Open Anyway**.

</details>

## Getting started

1. Open Notch Island. The island appears at the top of your MacBook's screen and the settings window opens.
2. Pick a preset or drag the sliders until it looks the way you like.
3. Play some music and point at the island to open the player.
4. Close the window. Notch Island keeps running in the menu bar. Click the notch icon there to change something later or to quit.

<div align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/settings-dark.png">
  <img src="docs/images/settings-light.png" alt="The Notch Island settings window with interaction options, presets, size and corner sliders" width="420">
</picture>
</div>

## Privacy

Notch Island runs entirely on your Mac. There are no accounts, no analytics and no network requests. The only thing it saves is your settings.

To show what's playing, Notch Island reads the same Now Playing information as Control Center. On macOS 15.4 and later, Apple no longer shares it with other apps, so there Notch Island asks Music and Spotify directly and macOS asks you once for permission.

## Building from source

Notch Island is written in Swift with SwiftUI and AppKit. You need macOS 13 or later and the Xcode Command Line Tools (`xcode-select --install`). No Xcode project, no dependencies.

```sh
git clone https://github.com/sinqanz/notch-island.git
cd notch-island
./build.sh
```

| Command | What it does |
|---------|--------------|
| `./build.sh` | Builds `Notch Island.app` for Intel and Apple silicon and packs it into `dist/NotchIsland-macos.dmg` |
| `swift Tools/make_icon.swift icon.png` | Draws the app icon |
| `"build/Notch Island.app/Contents/MacOS/NotchIsland" --now-playing` | Shows what Notch Island sees playing right now |
| `"build/Notch Island.app/Contents/MacOS/NotchIsland" --render-island build` | Draws the island in all three states, with a made-up song |
| `"build/Notch Island.app/Contents/MacOS/NotchIsland" -NIDemo YES -NIDemoLoop YES` | Opens and closes the island on its own with a made-up song, for screen recordings |
| `"build/Notch Island.app/Contents/MacOS/NotchIsland" -NIWelcomePage 2` | Opens the welcome on a given page (0 is the hello), for screenshots |
| `"build/Notch Island.app/Contents/MacOS/NotchIsland" -NIAppearance dark` | Shows the app in `dark` or `light` whatever the Mac is set to, for screenshots of both |
| `"build/Notch Island.app/Contents/MacOS/NotchIsland" -NIActivity charging` | Shows a live activity every seven seconds (`charging`, `low`, `headphones` or `volume`), or starts a five-minute timer (`timer`), for screenshots and recordings |
| `swift Tools/make_promo.swift docs/images build/icon-1024.png build` | Draws the images in this README (run the two commands above first) |

### Adding a Mac model

Add the model to `Sources/MacModels.swift`, check the island on the real machine, then add a row to [Supported Macs](#supported-macs) and an entry to the [changelog](CHANGELOG.md).

## Contributing

Ideas, bug reports and pull requests are welcome. The quickest way to help is to [request your Mac](https://github.com/sinqanz/notch-island/issues/new?template=mac-model.yml) and tell us how the island looks on it.

If Notch Island makes your Mac a little nicer, a ⭐ on GitHub helps other people with older Macs find it.

## License

Notch Island is released under the [Apache License 2.0](LICENSE).

<br>

<div align="center">
  <sub>Mac, MacBook Pro and Dynamic Island are trademarks of Apple Inc. Notch Island is an independent project and isn't affiliated with or endorsed by Apple.</sub>
</div>
