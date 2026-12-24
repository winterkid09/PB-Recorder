# Changelog

What changes for players, newest first. The format is [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the
versions follow [semantic versioning](https://semver.org).

## Unreleased

The change marked \* needs the next beta of the plugin manager as well.

### Added

- \* **Single folder mode**, under **Output folder** in the plugin's settings: every file goes directly into the output folder
  instead of a folder for each map. Switching it asks whether to move the existing files too.

### Changed

- The button that makes a **New re-encode** says **Add to queue** while another re-encode is under way.

## [1.0.1] - beta 2

The fixes marked \* need beta 2 of the plugin manager as well.

### Added

- A logo.
- \* File names that say what each video is: `Src00` for the source recording, `Enc01` and up for its re-encodes, then the
  encoder. Every one is different, so nothing is written over. Older videos keep their names.
- The log says when Auto switches the video encoder, and why.

### Fixed

- \* **Slow down re-encoder** paused the re-encodes that were already waiting or running. It now reaches them at once.
- \* A PyroWave recording that can't keep up lowers the frame rate for the next run, then the resolution, as the other
  encoders did.
- \* Changed settings weren't used while you kept restarting. The next run now takes them.

## [1.0.0] - 2026-12-24, beta 1

The first public version.

### Added

- Records your runs in the background and saves a video of personal bests, or only of medals, Top 10 or world records.
- Recording with H.264, H.265 or AV1 on the graphics card, or PyroWave, into memory first.
- Automatic resolution, frame rate, bitrate, encoder and memory buffer, which take the map's length into account.
- Re-encoding to MP4 within a file size, with a prediction of the number of files and their quality.
- A History tab with every recording and its re-encodes: make another, switch, cancel, try again, delete. Each run shows its
  title card, and a slideshow of the run while the mouse is over it.
- Which source recordings to discard, when to discard a recording early, and the audio codec (MP3, Opus or AAC).
- A Debug tab with the recorder's state, the last error and the log; its button turns yellow or red when something is wrong.
- A map intro in front of re-encodes.
- A menu that is dragged by the strip along its top, stays where you leave it and shrinks to that strip. The recorder's status
  can be dragged too while the cursor is shown.
- A choice when the game is closed during a re-encode: finish it first, close now or go back.
