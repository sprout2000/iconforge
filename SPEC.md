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
- Editing the image, such as cropping it or adding a background. Only margins can be added
- Choosing which sizes an icon file contains, or using a different image for each size
- Converting several images at once
- Opening images from the Finder with **Open With**

## 2. Opening an image

### Ways to open

- Drag and drop anywhere onto the window
- **Open…** (⌘O), or **Choose File…** in the window

### Behavior

- If several files are dropped, only the first one is opened.
- Any file can be chosen, and the alias of a file opens its original, also through a symbolic link.
- The type is decided by what the file contains, not by its name: a PNG starts with the PNG signature, and the outermost element of an SVG is `svg`, in any encoding and with any prefix. Only the first megabyte is searched, so that other large files aren't read as a whole.
- If another image is opened before the previous one has finished opening, the latest one that can be opened wins.
- If opening takes longer than 0.4 seconds, a progress indicator appears. Nothing can be saved in the meantime.
- No image can be opened, and no option changed, during an export. Nothing can be opened or saved while a dialog or a message is shown.
- A PNG is turned if its orientation says so.
- If an SVG gives only its width or height, as an attribute or in its `style`, the other follows from its `viewBox`. If only a relative length such as `1em` or `50%`, or one with an unknown unit, is given, or two with different units or percentages, the size is that of the `viewBox`. If the sides have different absolute units, or there is one but no `viewBox`, both are converted to pixels. With a relative or unknown unit but no `viewBox`, the size is the one that macOS reads.
- All formats that the image allows are selected.
- The image is kept in memory. Later changes to its file have no effect until it's opened again.
- If a file can't be opened, the current image stays.

### If a file can't be opened

| Cause | Message |
| --- | --- |
| Neither PNG nor SVG | “This file isn’t a PNG or SVG image.” |
| It can't be read as an image, or parts or pixels of the PNG are missing or have a wrong checksum | “This image can’t be read. The file may be damaged.” |
| macOS can't read an SVG of more than 10 MB. This happens if its long attributes, such as embedded images and paths, have more than about 10 million characters in total | “This SVG can’t be read. It may contain more data than macOS supports, such as images of more than about 7 MB in total, or be damaged.” |
| Nothing is visible in an SVG | “Nothing is visible in this SVG. macOS may not support what it uses.” |
| Anything else, such as missing permissions | The error from macOS |

The name of the file comes first, or “Dropped file” if macOS doesn't hand it over. If several files fail, their messages appear one after another.

## 3. Input requirements

The window lists five requirements as long as no image is open. After that, it says how the image meets those that apply to it, each with a symbol.

| Requirement | PNG | SVG |
| --- | --- | --- |
| Square | Required | Required |
| 1024 × 1024 px or larger | Required for ICNS. 256 × 256 px is enough for ICO | Doesn't apply |
| Transparency | Recommended: an alpha channel | Doesn't apply |
| sRGB | Recommended. Other color spaces are converted | Doesn't apply |
| SVGs can have any size | Doesn't apply | Recommended: no embedded bitmap image, mask, or filter |

| Symbol | Meaning |
| --- | --- |
| Green check mark | Met |
| Orange exclamation mark | Not met, but this alone doesn't rule out the image |
| Red cross | Not met |
| Blue “i” | A note: macOS may not draw some SVG features. Only for SVGs |

- If an SVG uses an image from another file, or one that can't be read or is cut off, another line with an orange exclamation mark says that a crossed red box may appear instead. It also appears for images that are hidden or never used, for JPEGs that only lack their end marker, and if one of two different links of an image works. The image can still be converted.
- An ICO or a compressed BMP image in an SVG may not be reported if it's cut off.
- macOS draws the masks and filters of an SVG at one pixel per unit of its coordinates, and then scales them. They count as blurry if both sides of its `viewBox`, or of the SVG if it has none, are shorter than 1024, even if they are never used. Scaling within the file isn't considered.
- An image counts as square if its width and height differ by at most 0.1% of the longer side. Its shorter side decides whether it's large enough.
- A PNG has transparency if it has an alpha channel, even if every pixel is opaque, or if it defines transparent colors.
- RGB colors without a profile count as sRGB. With one, some of its colors are compared with those of sRGB, whatever its name. Grayscale images don't count as sRGB.

### Formats

| Image | ICO | ICNS |
| --- | --- | --- |
| Square SVG of any size | Yes | Yes |
| Square PNG, 1024 px or larger | Yes | Yes |
| Square PNG, 256 to 1023 px | Yes | No |
| Square PNG, smaller than 256 px | No | No |
| Not square | No | No |

If no format is possible, the options are dimmed. The requirements marked with a red cross say why: the image isn't square, or the PNG is too small.

## 4. Window

The left side is always the same. The right side changes once an image is open.

| Area | Contents |
| --- | --- |
| Drop zone (left) | An invitation to drop a file, or the opened image. It's highlighted while a file that can be opened now is dragged over the window |
| **Choose File…** (left) | Opens an image, also in place of the current one |
| Introduction (right, without an image) | The formats and the list of requirements |
| Image (right, with an image) | The file name, type, and size, how the image meets the requirements, the options, **Convert and Save…**, and the previews |

- The content area is 820 × 585 points.
- Images are shown on a checkerboard, which is visible where they are transparent.
- Colored text, and text on a color, has a contrast of at least 4.5:1, and symbols 3:1. With **Increase contrast** in the system settings, it's 7:1 and 4.5:1.

### Options

| Option | Default |
| --- | --- |
| ICO (Windows) | On if the image allows it |
| ICNS (macOS) | On if the image allows it |
| Add macOS-style margins to ICNS | Off |

- Formats that the image doesn't allow are dimmed and can't be selected.
- With margins, the artwork takes 824 of 1024 px, as in Apple's templates, and the rest is transparent. At smaller sizes, the margin is rounded to whole pixels. ICO files never get them.
- The margins can only be changed while ICNS is selected. The setting is kept for the next image, but not after quitting.

### Previews

- 16, 24, 32, 48, and 64 px, with one pixel of the icon for each point. If only ICNS is selected, there are just the sizes that the file contains: 16, 32, and 64 px, with the margins if they are turned on.
- If both formats are selected and the margins are turned on, ICO and ICNS each have a row of small sizes, as they look different.
- ICNS at 128 points, with the margins if they are turned on. It's only shown if the image allows ICNS.
- There are no previews if the image allows no format.

### Keyboard shortcuts

| Key | Action |
| --- | --- |
| ⌘O | Open |
| ⌘E | Convert and save |

If the window is in the Dock, it comes back for every dialog and message.

## 5. Export

**Convert and Save…** (⌘E) is available if at least one format is selected and no export is running.

1. IconForge asks for a folder, starting with the one of the image.
2. If files with the same names exist there, it lists them and asks whether to replace them. **Cancel** ends the export without writing anything. If there is a folder with such a name, or if symbolic links lead ICO and ICNS to the same file, a message says so and nothing is written.
3. The files are created and saved.
4. “Saved” and **Show in Finder** appear. They disappear when an option changes, another image is opened, or another export starts. If the files were moved or deleted, **Show in Finder** says so.

- Nothing is saved unless all selected formats could be created.
- The files are then saved one after another. If saving one fails, the error from macOS is shown, or that the folder is missing. If ICO was already saved and the folder is still there, the message says so.
- Each file is written completely before it takes its place, so an unfinished file never appears. Only on volumes such as exFAT, a new file may be empty for a moment. If that fails, or a file may not be deleted, the old file stays.
- If a file with the same name has appeared since the question, even while the new one is written, the export fails instead of replacing it.
- If a file to replace is a symbolic link, its original is replaced and the link stays.
- Quitting or closing the window during an export waits until it's finished.
- The selected formats aren't remembered for the next image or launch.

### File names

The files are named after the image, with the extension of the format: `Logo.png` becomes `Logo.ico` and `Logo.icns`. Only the extension of an image is left out, so `Logo v1.2` becomes `Logo v1.2.ico`. If an existing file is replaced, that includes the image itself, in case its name already has one of these extensions. The new file keeps the Finder tags and comment of the old one, unless that was read-only, but not a custom icon.

### Drawing

- An SVG is drawn anew at each size. A PNG is scaled down by averaging its pixels.
- The images are in sRGB with 8 bits per channel and an alpha channel.
- An image that is very slightly off square is stretched to fill it.
- SVGs are drawn by macOS, which doesn't support every SVG feature. In place of images from other files, and of embedded ones that it can't read, it draws a crossed red box, or nothing within embedded SVGs.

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

The two smallest are stored as ARGB because macOS doesn't show them reliably as PNG. Their channels are stored one after another, each with its own run-length compression, and a zero byte at the end, as `iconutil` ignores the last byte.

## 7. Code structure

| Location | Purpose |
| --- | --- |
| `IconForge/App/IconForgeApp.swift` | The window and the menus |
| `IconForge/App/AppDelegate.swift` | Finishes an export before quitting |
| `IconForge/Model/ForgeModel.swift` | State and actions for the image, the formats, and the export |
| `IconForge/Model/SourceImage.swift` | The opened image, and the formats it allows |
| `IconForge/Model/Requirement.swift` | Checks the input requirements |
| `IconForge/Model/IconFormat.swift` | The formats and their sizes |
| `IconForge/Model/RenderedIcon.swift` | The image drawn at one size |
| `IconForge/Services/ImageLoader.swift` | Recognizes and reads PNG and SVG files |
| `IconForge/Services/PNGChecker.swift` | Finds damaged PNG files |
| `IconForge/Services/SVGDetector.swift` | Recognizes SVG files |
| `IconForge/Services/SVGSize.swift` | Completes the size of an SVG |
| `IconForge/Services/IconRenderer.swift` | Draws the image at each size |
| `IconForge/Services/IconExporter.swift` | Names and saves the icon files |
| `IconForge/Services/FilePanels.swift` | The system dialogs |
| `IconForge/Encoding/ICOEncoder.swift` | The ICO format |
| `IconForge/Encoding/ICNSEncoder.swift` | The ICNS format |
| `IconForge/Encoding/RunLengthEncoder.swift` | The compression of the small images in ICNS files |
| `IconForge/Encoding/Data+Integers.swift` | Writes integers in either byte order |
| `IconForge/Views/ContentView.swift` | The window, before and after an image is opened |
| `IconForge/Views/ImagePanel.swift` | The opened image: options, saving, and previews |
| `IconForge/Views/ImageReport.swift` | How the opened image meets the requirements |
| `IconForge/Views/` | The rest of the user interface |
| `IconForge/Localizable.xcstrings` | Texts in both languages |
| `IconForgeTests/` | Automated tests |
