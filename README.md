<h1 align="center">
  <a href="GlitterDeckApp/Assets.xcassets/AppIcon.appiconset/icon_512x512@2x.png"><img src="GlitterDeckApp/Assets.xcassets/AppIcon.appiconset/icon_256x256.png" width="128" height="128" alt="GlitterDeck"></a>
</h1>

<p align="center">
  <strong>GlitterDeck</strong> controls RGB lighting on Glorious and SteelSeries USB devices from your Mac.
</p>
<p align="center">
  <a href="https://github.com/yunapotamus/GlitterDeck/releases/latest"><strong>Download for macOS</strong></a>
  · <a href="#build-from-source">Build from source</a>
  · <a href="#faq">FAQ</a>
</p>

## Supported devices

GlitterDeck runs on **macOS 15 or later** on Apple silicon and Intel Macs. You can use any supported device on its own or connect all three.

| Device | USB vendor and product IDs | Name you may see in System Information |
| --- | --- | --- |
| Glorious GMMK keyboard (SONiX) | `0c45:652f` | USB DEVICE |
| Glorious Model D mouse (wired) | `258a:0033` | Wired Gaming Mouse |
| SteelSeries Apex 3 TKL (1.2.0 or later) | `1038:1622` | SteelSeries Apex 3 TKL |

The full-size Apex 3 uses a different lighting protocol. To check yours, open **System Information → USB**
and compare the **Vendor ID** and **Product ID** with the table.

## Install

**Upgrading from Glorious 1.0.0?** Quit Glorious before opening GlitterDeck. macOS treats
GlitterDeck as a new app, so you'll need to [grant Input Monitoring](#allow-input-monitoring)
again. Once GlitterDeck works, you can remove the old Glorious app and its permission entry.

1. Open the [latest release](https://github.com/yunapotamus/GlitterDeck/releases/latest) and download the
   **.dmg** file under **Assets**.
2. Open the disk image, drag **GlitterDeck** to **Applications**, then eject the disk image.
3. Open **GlitterDeck** from **Applications**.

### First launch

macOS may warn that **Apple could not verify GlitterDeck is free of malware**. The download is signed
ad hoc and hasn't been notarized by Apple. Only proceed if you trust the download.

You can inspect the source at the tag listed on the release page or
[build your own copy](#build-from-source). To check that your download matches the published file,
download the matching `.dmg.sha256` asset into the same folder and run
`shasum -a 256 -c GlitterDeck-1.2.0.dmg.sha256` there, substituting your version. Expect `OK`.

If you decide to open the downloaded app, dismiss the verification warning and go to
**System Settings → Privacy & Security**. Scroll to **Security**, find GlitterDeck, click **Open Anyway**,
and confirm. This option appears after an attempted launch. If macOS reports malware or says the app
will damage your Mac, stop and delete the download. See [Apple’s guide to opening apps safely](https://support.apple.com/en-us/102445).

### Allow Input Monitoring

The GMMK and Model D expose their lighting controls through a USB interface that also handles keyboard input.
That's why macOS requires [Input Monitoring](https://support.apple.com/guide/mac-help/mchl4cedafb6/mac)
even if you're only using the mouse. The Apex 3 TKL uses a separate lighting interface.
Only grant access if prompted. GlitterDeck uses this access to read and write device settings.
It doesn't record what you type or track pointer movements.

1. Click **Grant Access…** in GlitterDeck.
2. In **System Settings → Privacy & Security → Input Monitoring**, turn on **GlitterDeck**.
   If it isn't listed, click **+** and select the app from **Applications**.
3. Quit and reopen GlitterDeck if prompted. Otherwise, click **Try Again**.

### What’s that icon in the menu bar?

Starting with **macOS 27.3**, macOS may show a [privacy indicator](https://www.macworld.com/article/3289705/apple-has-a-handy-new-menu-bar-icon-in-macos-27-3-heres-what-it-does.html)
while GlitterDeck has access to your devices.

| Example | What it means |
| :---: | --- |
| <img src="GlitterDeckApp/Assets.xcassets/AppIcon.appiconset/icon_32x32@2x.png" width="26" height="26" alt="GlitterDeck app icon"> | macOS may show the GlitterDeck icon when GlitterDeck is the only app using this access. |
| <img src="docs/menu-bar-indicator.svg" width="56" height="26" alt="Blue pointer over stacked layers with the number 2"> | When several apps have access, you may see a blue pointer over stacked layers. The number counts apps. |

Click the indicator to see which apps have access. GlitterDeck may be listed as **Accessing keyboard
and mouse**. To change the lighting, use the GlitterDeck window.

## Change your lighting

Select **GMMK**, **Apex 3 TKL**, or **Model D** at the top of the window. Changes apply automatically
to the selected device. Try **Fixed** for a steady color or **Off** to turn the lights off.

The GMMK and Model D save changes to the active hardware profile. On the Apex 3 TKL, you can adjust
brightness without changing the current effect, choose **Rainbow Wave**, or choose **Eight Zones**
and click a color well for each zone, numbered from left to right.

The Apex reports brightness but doesn't tell GlitterDeck its current colors. On first use, **Current
lighting** leaves the existing effect alone. GlitterDeck saves your changes on this Mac and restores
them when you open the app or reconnect the keyboard while the app is running.

## Build from source

Install Xcode with Swift 6 support and open it once to finish setup. With [Homebrew](https://brew.sh/)
installed, run these commands in Terminal to build the current source.

```sh
brew install xcodegen go-task
git clone https://github.com/yunapotamus/GlitterDeck.git
cd GlitterDeck
task test
task run
```

To build a specific release, add `--branch <tag>` after `git clone`. Your build still needs [Input Monitoring](#allow-input-monitoring).
See the [development guide](docs/DEVELOPMENT.md) for build commands, packaging, and device protocols.

## FAQ

### Is this an official Glorious or SteelSeries app?

No. I built this independently and have no affiliation with Glorious Gaming or SteelSeries.

### Is GlitterDeck free to use and distribute?

Yes, subject to the terms and exclusions of the [MIT + No Capture License (MITNC-1.1)](LICENSE).
GlitterDeck is source-available. When redistributing it, keep the full license, copyright notice,
SPDX identifier, and required attributions intact. The software is provided as is, without warranty.

### Why did the app ask for permission again after an update?

An update can change the app's ad-hoc signature. If GlitterDeck loses access, quit it, remove the old
entry in **Input Monitoring**, add the current copy, and reopen it.

### Why is the brightness slider missing on my mouse?

The [wired Model D](https://www.gloriousgaming.com/pages/guide-model-d-wired) supports brightness
adjustments in **Fixed**, **Tail**, **Rave**, and **Wave**. Rainbow and breathing modes have fixed
brightness. GlitterDeck only changes lighting. DPI, button mappings, macros, and firmware are outside its scope.

### Can you add my keyboard or mouse?

[Open an issue](https://github.com/yunapotamus/GlitterDeck/issues/new) with the exact model, connection type,
macOS version, and USB vendor and product IDs. Leave out serial numbers. Models that use an existing
lighting protocol are usually easier to add. A different protocol needs new code and hardware testing.

### Can I report a bug or send a pull request?

[Bug reports and suggestions](https://github.com/yunapotamus/GlitterDeck/issues) are welcome. Please include
your device, app and macOS versions, what you tried, and what happened. I'm not accepting pull requests
at the moment.
