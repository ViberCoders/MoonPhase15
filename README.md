<p align="center"><img src="artwork/MoonPhase15-icon.png" width="128" alt="MoonPhase15 icon"></p>

# MoonPhase15

The phase of the moon in your status bar and on your Lock Screen, for iOS 15 rootless jailbreaks (built for Dopamine). Works offline.

- Minimal or real-photo moon, set separately for the status bar and the Lock Screen
- Lock Screen size and position, with a live preview in Settings
- Lock Screen moon opacity
- Hold the Lock Screen moon for the phase name, percent lit, moonrise, days since and until a full moon, and the next full moon
- A heads-up on full moon and eclipse nights
- Tap the moon on those nights for its own animation; eclipse glasses on solar eclipse days
- Preview every animation in Settings
- Moonrise from your time zone, a city list or Find Me
- Southern hemisphere view
- Tap the Lock Screen moon to run through a month
- Works with [StatusMod15](https://github.com/ViberCoders/StatusMod15): the moon is part of the clock text, so it moves with the clock

Version 1.3.0.

## How it works
It runs in SpringBoard only, which also draws the status bar inside apps. The moon's phase is worked out on the phone.
Settings from MoonPhase / PhaseMoon carry over on first start, except the old vertical offset, which measured something different.

## Build
With [Theos](https://theos.dev) and the iOS 15.6 SDK: `make package FINALPACKAGE=1`

`tests/run.sh` checks the moon maths against `ephem` and runs the status bar and settings code against stand-in iOS classes on Linux.
`artwork/icon.py` redraws the icon (needs `cairosvg`).

## Credits
Inspired by rainwolf (MoonPhase / PhaseMoon). All code here is new.

The moon photos in `layout/` come from rainwolf's original package. Their original source and licence are not stated there; check them before redistributing.
