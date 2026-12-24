# PB Recorder

A plugin for **Ballest of Them All** that records your runs and saves a video when you set a personal best. Recording
goes on in the background; a run that isn't a PB leaves nothing behind.

It needs its own build of the [Ballest plugin manager](https://github.com/winterkid09/ballest-plugin-manager), which
does the recording. No OBS or FFmpeg needed. It doesn't change physics, race times or what is sent to the leaderboards.

## Key features

- **Only your PBs**: or only medals, Top 10 or world records. The game itself says what counts.
- **Recorded to memory**: a run is written to disk only when it is kept or memory runs low.
- **Fits a file size**: re-encodes to an MP4 under the size you choose, at the best quality that fits, and splits what
  doesn't fit.
- **Automatic settings**: size, frame rate, bitrate and encoder follow the game, the graphics card and the map's length.
- **Many encoders**: H.264, H.265 and AV1 on the graphics card, PyroWave for very high quality sources, and H.264 or
  AV1 on the processor for re-encodes.
- **History**: every recording with its re-encodes. Make another with other settings, find the files or delete them.
- **Map intro**: a card with the map, its maker, your name and your time opens each re-encode.

## Prerequisites

- Windows 11, or Windows build 20348 or later.
- A graphics card that can encode H.264, H.265 or AV1, with a current driver. PyroWave needs Vulkan.
- 16 GB of memory or more is recommended. PyroWave takes about 2 GB per minute at 1080p120.
- Recording under Proton (Linux, Steam Deck) doesn't work yet.

## Installation

> **PB Recorder is in beta.** To test it, install the plugin manager from its `native-recording` branch, as
> [its README](https://github.com/winterkid09/ballest-plugin-manager/tree/native-recording#install) says.

PB Recorder installs from inside the game, in two steps:

1. Close the game and install the [plugin manager's recording build](https://github.com/winterkid09/ballest-plugin-manager/tree/native-recording#install).
   If you use the stock plugin manager, this replaces it; your plugins and their settings stay.
2. Start the game, click **plugins** in the footer, open **browse** and get **PB Recorder**. **PB recorder** is then in
   the footer too.

The stock plugin manager doesn't list PB Recorder, as it can't record.

**Updating**: the plugin manager offers new versions of PB Recorder in the game. For a new version of the plugin manager
itself, install it again as in step 1.

**Uninstalling**: remove PB Recorder in the plugin manager, or everything with the plugin manager's `./uninstall.sh`. Your
videos stay.

## Usage

### Record your first PB

1. Click **PB recorder** in the footer, then turn on the switch at the bottom right: it says **Active**.
2. Enter a map. The recorder needs a moment to get ready; the next attempt you start is recorded.
3. Set a PB. The video is in `Videos\Ballest`, in a folder named after the map, and its re-encode appears beside it.

### Share clips with a 10 MB limit

On the **Re-encoder** tab, set **Max file size** to 10 MB. Move the slider under the prediction to your run's length to
see how many files it takes and at what size and frame rate.

### Keep only your best runs

On the **Recorder** tab, set **Output criteria** to **Top 10** or a medal.

### Keep the full quality recording of a world record

On the **Recorder** tab, click **Discard source recording when** and move **WR** to **Never**.

The [user guide](docs/user-guide.md) explains every tab, option and automatic choice.

## Configuration

The window's tabs save themselves. These settings are on the plugin's own page in the plugin manager (footer, **plugins**,
then the cog):

| Setting | Default | What it does |
| --- | --- | --- |
| Output folder | `%USERPROFILE%\Videos\Ballest` | Where recordings and re-encodes are saved |
| Single folder mode | Off | Saves every file directly in the output folder, without a folder for each map |
| Memory usage ceiling | 90% | How full the PC's memory may get with Auto's buffer (50 to 95) |
| Start recorder at game launch | Off | Enables the recorder at every start |
| Re-encode after run | On | Makes a smaller MP4 of every kept recording |
| Re-encoder behavior during gameplay | Pause re-encoder | Or **Slow down re-encoder**, which goes on during runs |
| Prefer re-encoding from memory buffer | On | Doesn't write a source to disk if it would be deleted anyway |
| Map intro | On | The card in front of each re-encode |

The plugin reads no environment variables. The ones for building and testing are in [CONTRIBUTING.md](CONTRIBUTING.md).

## Project structure

```
info.toml                  the plugin's name, version and list of scripts
main.as                    start, frame loop, saving, turning the recorder on and off
src/
  constants.as             limits, lists and texts
  controls.as              number fields, sliders, Auto boxes, sections and the bottom row
  state.as                 widgets, plugin settings and current choices
  recorder-tab.as          the Recorder tab and its Auto choices
  reencoder-tab.as         the Re-encoder tab and the size prediction
  history-tab.as           the History tab
  recorder-sections.as     the Recorder tab's sections: sources to discard, discarding early
  debug-tab.as             the Debug tab
docs/user-guide.md         every option in detail
tools/check.py             the checks that need no game or plugin manager
```

Capturing, encoding and re-encoding are C++, in
[`src/host/recorder`](https://github.com/winterkid09/ballest-plugin-manager/tree/main/src/host/recorder) of the plugin
manager.

## License

MIT, see [LICENSE](LICENSE). The plugin manager's build also contains other libraries under their own licenses, listed in
its `THIRD-PARTY-NOTICES.txt`.
