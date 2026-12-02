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
- The NOS-specific **Bitstream Vera Sans Mono** font included in this repository (`Android_VeraMono.ttf`).

### Font installation

The regular Bitstream Vera Sans Mono font is not sufficient. This package requires the NOS-specific variant containing the mosaic glyphs in the Private Use Area (U+F020–U+F07F).

The font file is included in this Git repository, but is not installed automatically.

On macOS:

1. Open `Android_VeraMono.ttf` from the repository.
2. Font Book will open.
3. Click **Install Font**.
4. Restart Emacs.

## Installation

Once the package is available on MELPA, install it with:

```elisp
(package-install 'teletext-nos)
```

Or use `use-package`:

```elisp
(use-package teletext-nos
  :after teletext)
```

Until the MELPA recipe has been accepted, you can install directly from GitHub with Quelpa:

```elisp
(use-package teletext-nos
  :quelpa (teletext-nos
           :fetcher github
           :repo "Ikuyu/emacs-teletext-nos"))
```

## Usage

Start Teletext with:

```text
M-x teletext
```

Then select **NOS** as the network.

The NOS provider registers itself automatically when `teletext-nos` is loaded.

## License

MIT. See `teletext-nos.el` for the license notice.