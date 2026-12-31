<img src="assets/TweakMyIcons.png" width="128" alt="TweakMyIcons icon">

# TweakMyIcons

Add, change or remove tweak icons on rootless iOS 15 (Dopamine).

- Shows your icons in Settings, TweakSettings, tweak page headers and Zebra
- Add from Photos, Files, the clipboard, another tweak or the built-in icon maker (symbols or emoji, any color)
- Search, Missing Only, All Packages, Customized, Use in Zebra, Hide, Backup and Restore

Icons are stored in `/var/jb/var/mobile/Library/TweakMyIcons`. No package files are edited.
Reopen Settings or Zebra to see changes.

## Status

Version 1.0.1

## Build

With [Theos](https://theos.dev) and the iOS 15.6 SDK:

    make package

This builds arm64 (up to A11). For A12 and newer, add `arm64e` to `ARCHS`
and build with a toolchain that supports the current arm64e ABI (Xcode).
