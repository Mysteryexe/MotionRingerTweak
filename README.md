# MotionRinger

My phone should ring when I’m out moving around, not when I’m sitting still. That’s the tweak.

It turns the ringer on after **8 seconds of moving** and goes back to silent after **25 seconds of stillness**. Walking, running, cycling and driving all count. You can change both delays and add a little haptic in **TweakSettings → MotionRinger**.

## Install

[Download MotionRinger](https://github.com/Mysteryexe/MotionRinger/releases/latest)

- **Rootless:** pick the `iphoneos-arm64` package.
- **Rootful:** pick the `iphoneos-arm` package.

Needs a jailbroken iPhone on iOS 15 or newer, plus PreferenceLoader and Cephei. Respring after installing, then turn it on in TweakSettings.

It uses iOS motion activity, not GPS, and pauses in Low Power Mode. No motion history is saved or sent anywhere.

## Build

With Theos, the iOS 14.5 SDK and Cephei set up, run `make release-rootless` or `make release-rootful`. Run `make test` for the motion rules. The public source builds with standard preference controls if the Mysteryexe theme library isn’t installed.

## Contact and support

<p align="center">
  <a href="https://mysteryexe.xyz/?motionringer"><img src="Preferences/Resources/mysteryexe.webp" width="420" alt="Contact Mysteryexe"></a><br>
  <a href="https://mysteryexe.xyz/hub/"><img src="Preferences/Resources/hub.webp" width="420" alt="Mysteryexe Hub"></a><br>
  <a href="https://ko-fi.com/mysteryexe"><img src="Preferences/Resources/duck.webp" width="420" alt="Support Mysteryexe on Ko-fi"></a><br>
  <a href="https://www.paypal.me/Mysteryexe"><img src="Preferences/Resources/paypal.webp" width="420" alt="Donate via PayPal"></a><br>
  <a href="https://havoc.app/package/reo"><img src="Preferences/Resources/reo.webp" width="420" alt="Reo on Havoc"></a>
</p>
