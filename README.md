# MotionRinger

My phone should ring when I’m out moving around, not when I’m sitting still. That’s the tweak.

**Your physical switch comes first.** When the orange stripe shows, MotionRinger keeps your phone silent and stops tracking motion. Flip back to Ring to resume. A phone without a detectable Ring/Silent switch stays under manual control.

In Ring mode, it turns the ringer on after **8 seconds of moving** and goes back to silent after **25 seconds of stillness**. Walking, running, cycling and driving all count. You can change both delays and add a little haptic in **TweakSettings → MotionRinger**.

## Install

[Download MotionRinger](https://github.com/Mysteryexe/MotionRinger/releases/latest)

- **Rootless:** pick the `iphoneos-arm64` package.
- **Rootful:** pick the `iphoneos-arm` package.

Needs a jailbroken iPhone on iOS 15 or newer, plus PreferenceLoader and Cephei. Respring after installing, then turn it on in TweakSettings.

It listens for iOS activity changes and, when available, walking pause/resume events. It doesn’t poll GPS or stream step counts. Both listeners stop in Low Power Mode and when the physical switch is on Silent. No motion history is saved or sent anywhere.

## Build

With Theos, the iOS 14.5 SDK and Cephei set up, run `make release-rootless` or `make release-rootful`. Run `make test` for the motion rules. The public source builds with standard preference controls if the Mysteryexe theme library isn’t installed.
