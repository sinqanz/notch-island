# Changelog

New Mac models arrive roughly once a month. Each release lists them first.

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
