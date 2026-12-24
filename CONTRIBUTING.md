# Contributing

Bug reports, ideas and pull requests are welcome. Open an issue before anything bigger than a fix, so the approach is
agreed first.

## Reporting a bug

Say what you did and what happened, with the Windows version, the graphics card, and the settings on the Recorder and
Re-encoder tabs. Attach the log: **Debug** in the PB Recorder window has **Open host.log**. It can contain your player name and file paths,
so look through it first.

## Setting up

The plugin runs only in the [plugin manager's recording build](https://github.com/winterkid09/ballest-plugin-manager), and
its recording code is there too. Clone both next to each other:

```bash
git clone https://github.com/winterkid09/ballest-PB-Recorder.git
git clone -b native-recording https://github.com/winterkid09/ballest-plugin-manager.git
cd ballest-plugin-manager
./build.sh                  # what this needs installed: docs/host.md, "Build"
./build.sh pyrowave         # optional
./install.sh --from-build   # installs the build, and ballest-PB-Recorder from the folder next to it
```

## Testing

| Command | What it does |
| --- | --- |
| `python tools/check.py` (here) | The files and versions agree, and no script uses `Console::` |
| `tools/tests/run.sh` (plugin manager) | Compiles this plugin against the real API, runs its script tests (`tools/tests/pb_recorder_test.as`) and tests the recorder without the game |

Then try the change in the game, on the test map (3805348161) or a map of your own.

These environment variables change what the plugin manager's scripts do. None of them is needed.

| Variable | Used by | Meaning |
| --- | --- | --- |
| `BALLEST_GAME_DIR` | `build.sh install` | The game's `Binaries\Win64` folder, if it isn't in Steam's default place |
| `PB_RECORDER_DIR` | `install.sh --from-build` | This repository's folder, if it isn't `../ballest-PB-Recorder` |
| `RECORDING_TEST=1` | `tools/tests/run.sh` | Also records a real window (Windows and a graphics card) |
| `VMAF_CAPTURE_TEST=1` | `tools/tests/run.sh`, with the one above | Also measures that recording's quality; `VMAF_WIDTH`, `VMAF_HEIGHT`, `VMAF_FPS`, `VMAF_MBPS` and `VMAF_SECONDS` set it up |

## Pull requests

- Branch from `main`, one subject per pull request. Say what you tested and what you couldn't.
- Write commit messages that say what changed and why, so the history can be read without the code.
- A change that needs new plugin manager code is two pull requests that link to each other.
- Add a line to `CHANGELOG.md` under **Unreleased** for anything a player notices, and update the user guide with it.
- Plugin settings, saved values and `info.toml`'s `files` keep their names: players' settings are saved under them.
- New scripts go in `info.toml`'s `files`, on its one line and in the order they are compiled.
- No `Console::` in scripts, and no built files.
- Texts a player reads are short and plain. A row's details go in its **(i)**.

By contributing you agree that your change is under this repository's [MIT license](LICENSE).

## Releasing

The version in `info.toml` follows [semantic versioning](https://semver.org): a fix raises the last number, a new feature
the middle one, and a change that breaks saved settings or needs players to act the first. The steps are in the plugin
manager's `docs/host.md`, "Releasing the recording build".
