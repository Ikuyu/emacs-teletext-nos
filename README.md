# emacs-teletext-nos

Read Dutch NOS Teletext pages in Emacs through the `teletext` package.

## Features

- Displays NOS Teletext pages using the original 40 × 25 character layout.
- Supports NOS colours, control codes, navigation and 2×3 mosaic graphics.
- Uses the NOS-specific Bitstream Vera Sans Mono font and its private-use mosaic glyphs.
- Caches recently retrieved pages for 60 seconds.

## Requirements

- Emacs 24.3 or later.
- The Emacs `teletext` package (version 0.1 or later).
- The NOS-specific **Bitstream Vera Sans Mono** font.

**Font note:** the regular Bitstream Vera Sans Mono distribution is not sufficient. The NOS font variant must contain the mosaic glyphs in the Private Use Area (U+F020–U+F07F). Install that font in your operating system and restart Emacs before opening Teletext. On macOS, open the font file with Font Book and choose **Install Font**.

The font is not bundled with this package.

## Installation

Once the package is available on MELPA, install it with:

```elisp
(package-install 'teletext-nos)
```

Or with `use-package`:

```elisp
(use-package teletext-nos
  :after teletext)
```

Until the MELPA recipe has been accepted, install directly from GitHub with Quelpa:

```elisp
(use-package teletext-nos
  :quelpa (teletext-nos
           :fetcher github
           :repo "Ikuyu/emacs-teletext-nos"))
```

## Usage

Start Teletext with:

```
M-x teletext
```

Then select **NOS** as the network. The provider also registers itself automatically when `teletext-nos` is loaded.

## License

MIT. See the license notice in `teletext-nos.el`.
