# IconForge Specification

This document describes how IconForge 0.1.0, an icon file creator for macOS, currently behaves.
See [README.md](README.md) for how to build and test it.

## 1. Overview

- Open a PNG or SVG image and create a Windows icon (ICO), a macOS icon (ICNS), or both from it.
- The original image is never modified, unless an exported file replaces it (see [File names](#file-names)).

| Item | Details |
| --- | --- |
| System | macOS 14 or later |
| Technologies | SwiftUI, AppKit, Core Graphics, and ImageIO, with no third-party libraries |
| Languages | English, Japanese |
| Appearance | Light and dark, following the system |
| Windows | One, with a fixed size. Closing it quits the app |
| App Sandbox | Not used (the hardened runtime is enabled) |

### Out of scope

- Images other than PNG and SVG
- Editing the image, such as cropping it or adding a background
- Choosing which sizes an icon file contains, or using a different image for each size
- Converting several images at once
- Opening images from the Finder with **Open With**

## 2. Opening an image

### Ways to open

- Drag and drop anywhere onto the window
- **Open…** (⌘O), or **Choose File…** in the window

### Behavior

- If several files are dropped, only the first one is opened.
- The type is decided by what the file contains, not by its name: a PNG starts with the PNG signature, and any other file that contains `<svg` is read as an SVG.
- If another image is opened before the previous one has finished opening, the latest one wins.
- All formats that the image allows are selected.
- The image is kept in memory. Later changes to its file have no effect until it's opened again.
- If a file can't be opened, the current image stays.

### If a file can't be opened

| Cause | Message |
| --- | --- |
| Neither PNG nor SVG | “This file isn’t a PNG or SVG image.” |
| It can't be read as an image, or the PNG was cut off | “This image can’t be read. The file may be damaged.” |
| Anything else, such as missing permissions | The error from macOS |

## 3. Input requirements

The window lists five requirements. Once an image is open, a symbol shows whether it meets each of them.

| Requirement | PNG | SVG |
| --- | --- | --- |
| Square | Required | Required |
| 1024 × 1024 px or larger | Required for ICNS. 256 × 256 px is enough for ICO | Doesn't apply |
| Transparency | Recommended: an alpha channel | Doesn't apply |
| sRGB | Recommended. Other color spaces are converted | Doesn't apply |
| SVGs can have any size | Doesn't apply | Always met |

| Symbol | Meaning |
| --- | --- |
| Green check mark | Met |
| Orange triangle | Not met, but the image can be used |
| Red cross | Not met |
| Gray dash | Doesn't apply to this image. The row is dimmed |

- An image counts as square if its width and height differ by at most 0.1% of the longer side. Its shorter side decides whether it's large enough.
- A PNG has transparency if it has an alpha channel, even if every pixel is opaque.
- RGB colors without a profile count as sRGB. Grayscale images don't.

### Formats

| Image | ICO | ICNS |
| --- | --- | --- |
| Square SVG of any size | Yes | Yes |
| Square PNG, 1024 px or larger | Yes | Yes |
| Square PNG, 256 to 1023 px | Yes | No |
| Square PNG, smaller than 256 px | No | No |
| Not square | No | No |

If no format is possible, the window says why instead of offering the export: the image isn't square, or the PNG is too small.

## 4. Window

| Area | Contents |
| --- | --- |
| Drop zone | An invitation to drop a file, or the opened image with its file name, type, and size. It's highlighted while a file is dragged over the window |
| Requirements | The list described above |
| Output panel | The preview of the small sizes, the formats, and **Export…**. It appears once an image is open |

- The content area is 820 × 585 points.
- The small sizes are 128, 64, 48, 32, 24, and 16 px. Each pixel of the icon takes one pixel of the display, so on a Retina display they appear at half the size in points.
- Formats that the image doesn't allow are dimmed and can't be selected.

### Keyboard shortcuts

| Key | Action |
| --- | --- |
| ⌘O | Open |
| ⌘E | Export |

## 5. Export

**Export…** (⌘E) is available if at least one format is selected and no export is running.

1. IconForge asks for a folder, starting with the one of the image.
2. If files with the same names exist there, it lists them and asks whether to replace them. **Cancel** ends the export without writing anything.
3. The files are created and saved.
4. “Exported” and **Show in Finder** appear. They disappear when the selected formats change or another image is opened.

- Nothing is saved unless all selected formats could be created.
- The files are then saved one after another. If saving one fails, the error from macOS is shown, and files already saved stay.
- Each file is written completely before it takes its place, so an unfinished file never appears.
- The selected formats aren't remembered for the next image or launch.

### File names

The files are named after the image, with the extension of the format: `Logo.png` becomes `Logo.ico` and `Logo.icns`. If an existing file is replaced, that includes the image itself, in case its name already has one of these extensions.

### Drawing

- An SVG is drawn anew at each size. A PNG is scaled down with high-quality interpolation.
- The images are in sRGB with 8 bits per channel and an alpha channel.
- An image that is very slightly off square keeps its shape and is centered.
- SVGs are drawn by macOS, which doesn't support every SVG feature.

## 6. File formats

### ICO

| Size in pixels | Stored as |
| --- | --- |
| 16, 24, 32, 48, 64, 128 | Uncompressed 32-bit bitmap (BGRA) with a transparency mask |
| 256 | PNG |

The small images are bitmaps because some Windows programs and resource compilers can't read them as PNG. The mask marks only pixels that are fully transparent.

### ICNS

| Type | Size in pixels | Used for | Stored as |
| --- | --- | --- | --- |
| `ic04` | 16 | 16 pt | Compressed ARGB |
| `ic05` | 32 | 32 pt | Compressed ARGB |
| `ic11` | 32 | 16 pt @2x | PNG |
| `ic12` | 64 | 32 pt @2x | PNG |
| `ic07` | 128 | 128 pt | PNG |
| `ic13` | 256 | 128 pt @2x | PNG |
| `ic08` | 256 | 256 pt | PNG |
| `ic14` | 512 | 256 pt @2x | PNG |
| `ic09` | 512 | 512 pt | PNG |
| `ic10` | 1024 | 512 pt @2x | PNG |

The two smallest are stored as ARGB because macOS doesn't show them reliably as PNG. Their channels are stored one after another, each with its own run-length compression.

## 7. Code structure

| Location | Purpose |
| --- | --- |
| `IconForge/App/IconForgeApp.swift` | The window and the menus |
| `IconForge/Model/ForgeModel.swift` | State and actions for the image, the formats, and the export |
| `IconForge/Model/SourceImage.swift` | The opened image, and the formats it allows |
| `IconForge/Model/Requirement.swift` | Checks the input requirements |
| `IconForge/Model/IconFormat.swift` | The formats and their sizes |
| `IconForge/Model/RenderedIcon.swift` | The image drawn at one size |
| `IconForge/Services/ImageLoader.swift` | Recognizes and reads PNG and SVG files |
| `IconForge/Services/IconRenderer.swift` | Draws the image at each size |
| `IconForge/Services/IconExporter.swift` | Names and saves the icon files |
| `IconForge/Services/FilePanels.swift` | The system dialogs |
| `IconForge/Encoding/ICOEncoder.swift` | The ICO format |
| `IconForge/Encoding/ICNSEncoder.swift` | The ICNS format |
| `IconForge/Encoding/RunLengthEncoder.swift` | The compression of the small images in ICNS files |
| `IconForge/Encoding/Data+Integers.swift` | Writes integers in either byte order |
| `IconForge/Views/` | User interface |
| `IconForge/Localizable.xcstrings` | Texts in both languages |
| `IconForgeTests/` | Automated tests |
