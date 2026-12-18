# Changelog

New Mac models arrive roughly once a month. Each release lists them first.

## 4.0 – 2026-12-18

Notch Island 4 skips 3 and brings the biggest update yet: live activities, a timer, a new look and a welcome with a hello.

### New

- **A new look.** While the island shows something it rounds off into a pill, it springs open with a little bounce, and its content comes into focus as it grows. Closed, it still matches the notch you set.
- **Live activities.** For a moment, the island shows when you plug in (Charging 80%), when the battery runs low (at 20% and 10%), when headphones or AirPods connect, with their name, and a slim bar when you change the volume.
- **Timer.** Start a timer from the open island or the menu bar. The closed island shows the time left in orange. If music is playing, it moves into a small round bubble beside the island. Pause, resume or stop the timer in the open island; when it's done, you hear a sound.
- **A star and the output in the player.** The star adds the song playing in Apple Music to your favorites. The button on the right shows where the sound plays and lets you switch between the Mac's speakers, headphones, a display and AirPlay.
- **A welcome with a hello.** On the first launch, and once after updating, a handwritten hello greets you, then a short setup in the style of the Mac's own: choose your notch, your live activities and your apps.
- **Settings › Live Activities** turns each live activity on or off.
- **A blue icon** for Notch Island 4.

### Improved

- On a Mac with a real notch, live activities keep their words to the left and right of it, so nothing hides behind the notch.
- The sound bars in the open player sit next to the song, in the colours of its cover.

## 2.2 – 2026-12-17

### New

- **Apps in the island.** Drag an app from the Dock or Finder onto the island and it opens with a drop area. Let go, and the app sits in a row at the bottom of the open island, next to a round add button. Click an app to open it, or right-click it to show it in Finder or remove it. Up to six apps.
- **Settings › Apps.** Switch the row of apps on or off, see which apps are in it, remove them, or add them with Add Apps….

### Fixed

- The cover no longer looks greyed out when Notch Island can't tell which app is playing.

## 2.1 – 2026-12-13

### New

- **Keyboard shortcut.** Control-Option-N opens and closes the island from any app. It stays open until you press it again, click somewhere else or move the pointer over it and away. You can switch it off in the settings.
- **Open the music app from the cover.** Click the cover in the player to bring Music, Spotify or your browser to the front.
- **Reset to Defaults.** A button in the settings puts everything back to how it was on the first launch.
- **Version and links in the settings.** The bottom of the settings shows the version and links to the website, the release notes and the bug report form.

### Improved

- With Reduce Motion turned on in the macOS accessibility settings, the island opens with a short fade instead of the spring.
- Bug reports on GitHub now have their own form.

## 2.0.2 – 2026-12-13

### Fixed

- Tracks of an hour or more, like podcasts and long mixes, no longer have their times cut off next to the progress bar.
- VoiceOver reads the player's buttons as Previous Track, Play or Pause and Next Track instead of their symbol names, and the progress bar as the position in the track.
- The island no longer redraws every few seconds when nothing has changed, which saves a little energy.
- Two identical monitors no longer confuse the Display picker.
- The Open at Login switch shows the right state after changing it in System Settings.
- A very low island stays a plain notch while music plays instead of showing tiny artwork.

## 2.0.1 – 2026-12-12

### Fixed

- The settings window no longer runs off the bottom of the screen. On smaller screens it scrolls instead.
- The island no longer springs open while you drag a window, a file or text across the top of the screen.
- An open island stays open while you drag its progress bar, even if the pointer slips outside.
- Hiding the island while it's open now closes it.
- Numbers typed next to the sliders stay inside the slider's range.
- A display that's unplugged shows up as "Not Connected" in the Display picker.
- The player no longer briefly shows the previous song when a track changes.
- On macOS 15.4 and later, Notch Island asks Music and Spotify less often and uses less CPU.

## 2.0 – 2026-12-12

### New

- The island opens. Point at it and it springs open into a music player with artwork, song, artist, a progress bar you can drag and Apple-style play, pause and skip buttons.
- While music plays, the closed island shows the artwork and sound bars in the colours of the cover.
- Works with Music, Spotify and music in the browser. On macOS 15.4 and later Notch Island talks to Music and Spotify directly and asks once for permission.
- New Interaction settings: open the island on hover, on click or never, and turn the music view on or off.
- A light tap on the trackpad when the island opens.

### Changed

- Clicks still go straight through to the menu bar whenever the pointer isn't on the island.

## 1.0 – 2026-12-11

### New Macs

- MacBook Pro 13-inch (2017) – `MacBookPro14,1`, `MacBookPro14,2`
- MacBook Pro 15-inch (2017) – `MacBookPro14,3`

### Added

- A MacBook Pro-style notch at the top of the screen, with soft shoulders and smooth, continuous corners.
- True-to-size notch on Macs without one: as big as the notch of a 14-inch MacBook Pro, measured in millimetres.
- Settings for width, height, corner radius and shoulders, plus four presets: Real Notch, Wide, Medium and Large.
- Spring animation when the size changes.
- Works on the built-in screen and on external displays, in full-screen apps and on every Space.
- Menu bar icon, no Dock icon, clicks pass straight through the island.
- Optional Open at Login.
- Universal app for Intel and Apple silicon, macOS 13 Ventura or later.
