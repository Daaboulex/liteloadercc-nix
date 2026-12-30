# Design

## The pieces

| Piece | Kind | What it does |
|---|---|---|
| `liteloadercc` | package | The files of the loader and its base plugin, as upstream publishes them. Nothing is built. |
| `liteloaderccPlugins` | packages | One package for each plugin, with the plugin's directory under `share/liteloadercc/plugins`. |
| `claude-desktop-liteloadercc` | package | The Claude desktop app with the loader added to its archive. |
| [`add-loader.mjs`](../add-loader.mjs) | script | Adds the loader to `app.asar` and makes the app start from it. |
| `homeModules.default` | Home Manager module | Installs the app, links the plugins and writes the state file once. |
| [`scripts/update.sh`](../scripts/update.sh) | script | Finds a new tag of each source and pins it. |

## How this follows nixpkgs

nixpkgs packages an add-on that latches onto another app in three parts, and Discord with its mod
loaders is the model:

- The add-on is a package of its own.
- The host app takes the add-on in while it installs, and the original stays reachable.
- Each plugin is a package, and a module links the chosen ones into place.

`claude-desktop-liteloadercc` is an override of the app it is given, so it follows that app's
version and every fix applied to it.

## How the loader gets into the app

The app is an Electron program that starts from the file `main` names in the `package.json` of
`resources/app.asar`. `add-loader.mjs` does what LiteLoaderCC's own installer does on Linux:

- It appends the loader's files and a new `package.json` behind the existing contents, and writes
  a new header. No original file is moved or changed.
- It sets `main` to `loader/plugin-loader.cjs`. The loader starts the plugins and then runs the
  app's own start file.
- It refuses an archive that does not start from `.vite/build/launcher.js`, because that is the
  file the loader hands over to. A Claude release that starts elsewhere fails the build.

The install check of the package reads the result with nixpkgs' `asar`, a second implementation of
the format, and compares the app's start file with the original.

## Why a source is read before it moves

- A plugin and the loader run in the app's main process, where the sign-in lives.
- Upstream is one maintainer account. Its releases are built by its CI and are not signed.
- Its first release is from December 2026.

So the code of every pinned version was read, and [`sources.json`](../sources.json) records that:

| Field | Written by | Holds |
|---|---|---|
| `version`, `hash` | `scripts/update.sh` | The pinned tag and the hash of its source |
| `reviewed` | A person | The version and hash whose code was read |

- The check `sources-reviewed` fails while the two differ, and names the comparison to read.
- An update is pushed only when every check passes, so a new version ends as an open issue and a
  branch that holds the new pin. It lands when someone has read the changes and set `reviewed`.
- A tag that upstream moves changes the hash of its source, and the fetch fails.

## The licence of the loader

LiteLoaderCC is under the AGPL-3.0 with an addendum that grants no rights to one company and to
whoever acts for it. Not everyone may pass it on, so its package is marked as not free and not
redistributable, and a configuration has to allow it. The two plugins are plain AGPL-3.0 at the
versions pinned here.

This repository holds none of that code. Every build fetches it from upstream, and
`add-loader.mjs` is written for this repository against the asar format.

## What is fetched

The loader's repository also carries its installer, a prebuilt copy of it and analysis files.
The package fetches two folders only, `loader` and `builtin-plugins/liteloader-home`.
The two plugins are small repositories and are fetched whole.

## The first start and Claude Code

LiteLoaderCC's base plugin adds privacy switches to the `settings.json` of Claude Code when it
starts for the first time, and then records in its own state file that it did.

- Claude Code's documentation says two of those switches can make Remote Control unavailable.
- That file is often kept by something else, such as a dotfiles repository.

The module therefore writes the state file once, when there is none, with the record already set.
`claudeCodePrivacyDefaults` leaves the step to LiteLoaderCC. The state file is LiteLoaderCC's own
from then on and the module never writes it again.

## What the checks prove

| Check | Proves |
|---|---|
| `add-loader` | The script adds the loader, keeps every other file and refuses what it does not know. |
| `package-claude-desktop-liteloadercc` | The archive of the real app takes the loader. |
| `gui-starts-bare` | The app with the loader opens its window. |
| `first-start-leaves-claude-code-alone` | Every plugin loads, the loader hands over, and Claude Code's file is not written. |
| `first-start-unmarked-writes-switches` | Without the record the file is written, so the check above can fail. |
| `sources-reviewed` | No source is pinned whose code was not read. |

No check signs in, so nothing proves how Claude's service treats the app.
