# 🔨 IconForge

A small macOS app that creates Windows (`.ico`) and macOS (`.icns`) icon files
from a PNG or SVG image. Built with SwiftUI and Swift 6.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshot-dark.png">
  <img src="docs/screenshot-light.png" width="820"
    alt="The IconForge window with a PNG image, the requirements it meets, the formats to export, and previews at small sizes">
</picture>

## ✨ Features

- Open an image by drag & drop or with the Open dialog
- See at a glance whether the image meets the requirements
- Preview the icon at small sizes
- Add the margins of macOS icons to ICNS files
- Export ICO, ICNS, or both at once
- SVGs are drawn anew at each size, so every size stays sharp
- Other color spaces are converted to sRGB
- Light and dark appearance
- Localized in English and Japanese

## ⬇️ Download

Get the zip file for your Mac from the
[latest release](https://github.com/sprout2000/iconforge/releases/latest):

| Your Mac | File |
| --- | --- |
| Apple silicon (M1 or later) | `IconForge-<version>-arm64.zip` |
| Intel | `IconForge-<version>-x86_64.zip` |

Not sure which one you have? Choose **Apple menu › About This Mac**: it shows
a **Chip** on Apple silicon, and a **Processor** on Intel.

Unzip the file and move IconForge to your Applications folder. The app is
notarized by Apple.

## 🖼️ Input requirements

| | PNG | SVG |
| --- | --- | --- |
| Shape | Square | Square |
| Size for ICO | 256 × 256 px or larger | Any |
| Size for ICNS | 1024 × 1024 px or larger | Any |
| Alpha channel | Recommended | – |
| Color space | sRGB recommended | – |

SVGs are drawn by macOS, which doesn't support every SVG feature. Check the
preview, and convert text to paths if a font looks different.

## 📦 Output

| Format | Sizes in pixels |
| --- | --- |
| ICO | 16, 24, 32, 48, 64, 128, 256 |
| ICNS | 16, 32, 64, 128, 256, 512, 1024 |

In ICO files, the 256 px image is stored as PNG and the smaller ones as
bitmaps, for compatibility with older Windows programs. ICNS files contain the
standard and the Retina (@2x) images.

## 💻 Requirements

- macOS 14 Sonoma or later
- Xcode 16 or later to build

## 🔨 Building

1. Clone this repository.
2. Open `IconForge.xcodeproj` in Xcode.
3. Run the **IconForge** scheme.

You don't need an Apple Developer account: IconForge is signed to run locally
on your Mac. To sign with your own team instead, create `Config/Local.xcconfig`
(it is ignored by Git) with these two lines, replacing `YOUR_TEAM_ID` with your
team ID:

```
DEVELOPMENT_TEAM = YOUR_TEAM_ID
CODE_SIGN_IDENTITY = Apple Development
```

## 🗂️ Project structure

| Folder | Contents |
| --- | --- |
| `IconForge/App` | The app and its menus |
| `IconForge/Model` | The state of the window, and the rules for images |
| `IconForge/Encoding` | The ICO and ICNS file formats |
| `IconForge/Services` | Loading, drawing, exporting, and system dialogs |
| `IconForge/Views` | The user interface |
| `IconForgeTests` | The tests, in the same folders |

## 🧪 Testing

Unit tests use Swift Testing. Run them with **Product › Test** (⌘U) in Xcode,
or from the terminal:

```sh
xcodebuild test -project IconForge.xcodeproj -scheme IconForge -destination 'platform=macOS'
```

## 📄 License

MIT
