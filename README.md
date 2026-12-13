# MotionRinger

**Ring on the move. Quiet when still.**

MotionRinger turns the ringer on when you walk, run, cycle or ride in a moving car. When you stop, it gives you time to settle before switching back to silent. It doesn’t change media volume or move the physical switch.

## Install

[Download the latest release](https://github.com/Mysteryexe/MotionRinger/releases/latest) and open **one** package in your jailbreak package manager:

| Jailbreak | File ending |
| --- | --- |
| Rootless | `_iphoneos-arm64.deb` |
| Rootful | `_iphoneos-arm.deb` |

Both builds target iOS 15 or later on arm64 and arm64e. They require tweak injection, PreferenceLoader and Cephei 1.17 or later. MotionRinger stays inactive if SpringBoard lacks the required ringer controls or authorized Core Motion activity access.

After installation, respring and enable **TweakSettings → MotionRinger**. It starts off by default.

## Tune the timing

| Setting | Default | Range |
| --- | --- | --- |
| Ring after moving | 8 seconds | 3–60 seconds |
| Silence after stopping | 25 seconds | 8–120 seconds |
| Haptic on change | Off | On or off |

Short pauses won’t silence a call on your walk. If motion becomes uncertain, the pending change is canceled. You can still change the ringer manually: MotionRinger waits for another confirmed transition rather than continually overriding you. Turning it off restores the previous setting only if the last automatic change is still in effect.

## Power and privacy

MotionRinger listens for activity changes rather than sampling the accelerometer or polling location. It runs at most one one-shot timer and pauses in Low Power Mode. It doesn’t keep a motion history or send activity data anywhere. The contact and donation buttons open external sites only when tapped.

## Build

With Theos, an iOS SDK, Cephei headers and framework stubs, Python 3.9+ and `dpkg-deb` installed:

```sh
make test
make release-rootless
make release-rootful
```

Set `SYSROOT` if your SDK isn’t at `$THEOS/sdks/iPhoneOS14.5.sdk`. The release targets check each package in `packages/` and print its SHA-256 digest. The published builds use the Mysteryexe preferences theme. Without the optional theme library, the same controls build with standard Preferences cells.

## Contact and support

<p align="center">
  <a href="https://mysteryexe.xyz/?motionringer"><img src="Preferences/Resources/mysteryexe.webp" width="420" alt="Contact Mysteryexe"></a><br>
  <a href="https://mysteryexe.xyz/hub/"><img src="Preferences/Resources/hub.webp" width="420" alt="Mysteryexe Hub"></a><br>
  <a href="https://ko-fi.com/mysteryexe"><img src="Preferences/Resources/duck.webp" width="420" alt="Support Mysteryexe on Ko-fi"></a><br>
  <a href="https://www.paypal.me/Mysteryexe"><img src="Preferences/Resources/paypal.webp" width="420" alt="Donate via PayPal"></a><br>
  <a href="https://havoc.app/package/reo"><img src="Preferences/Resources/reo.webp" width="420" alt="Reo on Havoc"></a>
</p>
