# Waypanel

Waypanel is an early Flutter panel prototype for Linux. The first demo targets a
Sway-based desktop while leaving window management and Wayland protocols to the
compositor.

## Run the visual preview

Install Flutter's Linux desktop prerequisites, then run:

```sh
flutter pub get
flutter run -d linux
```

The app opens as a regular window with a short dark Material 3 panel along its
bottom edge, over a bundled mountain-night wallpaper. The apps button opens a
searchable, paged 3×3 app grid; Wi-Fi, battery, calendar, and app menus are
anchored popovers above the panel rather than modal dialogs. The Wi-Fi, battery,
and calendar applets each live in their own file under
`lib/src/`; app-wide colors and typography are configured in
`lib/src/waypanel_app.dart`. Keep
`flutter run` open while editing; saving Dart files triggers hot reload, or press
`r` in the terminal. Use your desktop's screenshot shortcut to capture the
preview.

This preview window is not yet a pinned panel or a Wayland layer surface. The
next Sway integration step is to add layer-shell support so the panel can stay
above windows and reserve screen space.

## Current prototype

- Lists visible application launchers from the user's
  `$XDG_DATA_HOME/applications` and the system application directories in
  `$XDG_DATA_DIRS` (normally `/usr/local/share/applications` and
  `/usr/share/applications`), with user entries taking precedence.
- Resolves themed PNG and SVG icons and launches entries through `gtk-launch`.
- Combines Wi-Fi, battery, volume, power profile, and brightness controls in
  one compact quick-settings popover. Network controls use NetworkManager
  (`nmcli`) for radio toggles, airplane mode, scanning, and connections.
- Reads battery status from `/sys/class/power_supply` and opens the calendar
  from the panel clock.
- Uses the distribution's `powerprofilesctl` service for available power
  profiles, and `brightnessctl` for the hardware brightness slider. These
  controls report an error when the matching system service or utility is not
  installed or accessible; Waypanel does not install a second power manager.
- Shows the local clock and adjusts default audio volume and mute with `pactl`.

The quick-settings menu needs NetworkManager's `nmcli` for network controls,
PipeWire or PulseAudio's `pactl` for audio, and `powerprofilesctl` for power
modes. Brightness targets the Linux display backlight through `brightnessctl`
or the kernel backlight interface. These use existing distro services and
tools; Waypanel does not install a separate power manager. If a control is
unavailable, its menu reports the underlying error rather than showing a
simulated state. The Wi-Fi network list opens in a centered modal.

## Checks

```sh
flutter test
flutter analyze
```
