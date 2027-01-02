# LegacyClonk for agents

This fork of [LegacyClonk](https://github.com/legacyclonk/LegacyClonk) adds a few functions for programs that play the game.
It is not an official LegacyClonk release. The LegacyClonk project does not support it. Please report problems with it here and not there.

- The branch `master` is a plain copy of upstream.
- A branch `agent-vNNN` is the upstream release `vNNN` plus the changes below. The current one starts from `v365`.
- The releases of this fork have tags like `v365-agent.1`.

## The changes

| Change | How to use it | Without it |
| --- | --- | --- |
| Game folder on macOS | The program without a window uses its own folder as the game folder. | Not switchable. Only the build without a window on macOS has it. |
| Random seed | The environment variable `CLONK_SEED=<number>` fixes the random seed of a round. | The seed comes from the time. |
| Frame steps | `CLONK_LOCKSTEP=1` stops the clock of the game. The console command `/step N` runs N frames. `/dumpmap <path>` writes the material of each landscape pixel to a file. | The clock runs the game. |
| Script functions | `GetMenuCaption`, `GetMenuItem`, `GetMenuItemCommand`, `MenuControl`, `GetObjectMessage` and `PlayerControl` read menus and messages and press keys. | The functions do nothing until a script calls them. |
| Goal count | At the end of a round, the log has the line `Goals fulfilled: X of Y.` | Not switchable. |
| Command pipe | `CLONK_COMMAND_PIPE=<path>` names a named pipe. The game with a window reads commands from it. | The game with a window reads no commands. |
| Network build number | Network games use the build number of upstream plus 1000000. This fork and the stock game refuse to join each other. | Not switchable. The build number in scripts, saved games, records and the log is the one of upstream. |

The commit messages on the branch have the details and the limits.
Set the file mode of the command pipe to 600. The game does not check who writes to it.

## The release files

| File | System | Programs |
| --- | --- | --- |
| `LegacyClonk-agent-linux-x86_64-no-window.tar.gz` | Linux x86-64 | `clonk`, `c4group` |
| `LegacyClonk-agent-linux-x86_64-window.tar.gz` | Linux x86-64 | `clonk` |
| `LegacyClonk-agent-macos-arm64-no-window.tar.gz` | macOS 11.3 or later, Apple silicon | `clonk`, `c4group` |
| `LegacyClonk-agent-macos-arm64-window.tar.gz` | macOS 11.3 or later, Apple silicon | `clonk.app` |
| `SHA256SUMS` | | The SHA-256 sums of the four archives |

Each archive holds one folder with the name of the file. In the folder are:

- the programs,
- `BUILD-INFO.txt`: the commit, the compiler and the libraries of this build,
- `COPYING` and `TRADEMARK`,
- `licenses/`: the licenses of the game and of the libraries inside the programs.

### How to start the game

1. Check the file: `sha256sum -c --ignore-missing SHA256SUMS` (Linux) or `shasum -a 256 -c --ignore-missing SHA256SUMS` (macOS).
2. Unpack it: `tar -xzf <file>`. On macOS, use `tar` too. It keeps the app complete.
3. Get the game data (next section) and put the files next to `clonk` or `clonk.app`.
4. Start the program from this folder.

The program with a window needs some libraries of the Linux system. On Ubuntu and Debian, this command installs them:

    agent/install-packages-linux.sh window-run

It needs an X11 screen. On a Wayland desktop, XWayland gives it one.

The programs for macOS have no signature of a known developer. If you downloaded the file with a browser, macOS refuses to start them.
This command permits the start: `xattr -dr com.apple.quarantine <folder>`.

The game refuses to run as `root`.

The main menu can offer an update. Do not accept it: it comes from upstream and replaces this program with the stock game.
You can switch the offer off in the options of the game, or with `EnableAutomaticUpdate=false` in the section `[Network]` of its configuration file.

## The game data

This fork does not publish the game data. The game needs `content.zip` (unpacked), `Graphics.c4g` and `System.c4g`
of the [upstream release v365](https://github.com/legacyclonk/LegacyClonk/releases/tag/v365).
This script downloads the three files, checks their SHA-256 sums and unpacks them:

    agent/get-game-data.sh <folder>

The game data has its own license, see `licenses/clonk_content_license.txt`. It does not permit commercial use.

## How to build from source

`versions.sh` holds the fixed versions. The scripts download the tools and libraries and check their SHA-256 sums.

Linux x86-64, on Ubuntu or Debian:

    agent/install-packages-linux.sh build window-build window-run test
    agent/build-linux.sh no-window        # or: window
    agent/package.sh no-window

macOS, Apple silicon:

    xcode-select --install
    brew install llvm@22 ninja
    agent/build-macos.sh no-window        # or: window
    agent/package.sh no-window

The archive is in `agent/out/dist/`. Test it with the game data:

    agent/inspect.sh agent/out/dist/<file>
    agent/get-game-data.sh agent/out/game-data
    agent/smoke-no-window.sh agent/out/dist/<file> agent/out/game-data      # or: smoke-window.sh

The Linux files of a release come from a build on Ubuntu 22.04. A build on a newer system can need a newer system to run.
On macOS, some versions are not fixed: the exact version of LLVM 22, Ninja, the macOS SDK and the linker. `BUILD-INFO.txt` names them.

## How to make a release

`.github/workflows/agent-release.yml` runs these scripts for each push to `agent-v*` and `claude/**` and for each pull request into `agent-v*`.
The Linux files and the macOS files from Apple silicon are built, inspected and started in a test.

GitHub often has no free Apple silicon runner and cancels a job that waits 15 minutes for one. Then two jobs start at the same time:

- a second attempt on Apple silicon, with the same tests,
- a build of the same arm64 programs on an Intel Mac. It inspects the files, but it cannot start the programs.

The release gets the files from Apple silicon if one of the two attempts succeeds, and otherwise the files from the Intel Mac. It never mixes them.
For files from the Intel Mac, the release notes and `BUILD-INFO.txt` say so. Start both macOS programs on an Apple silicon Mac before you publish such a release.
After a failed build or test on Apple silicon there is no fallback, and no release.

GitHub can mark the whole run as failed although the release files are good: an attempt without a runner counts as a failure.
The release files are complete when the job "Checksums" is green.

A pushed tag `v365-agent.<number>` also makes a draft release. Check the draft and test the app on a Mac, then publish it.

## Licenses

The source code has the ISC license, see `COPYING`. The changes of this fork have the same license.
The programs hold other libraries with their own licenses, see `licenses/libraries/` in each archive.
Two of them, FluidSynth (Linux only) and mpg123, have the LGPL 2.1. This source code and these scripts let you build the programs with other versions of them.

'Clonk' is a registered trademark of Matthes Bender. See `TRADEMARK` for the conditions.
