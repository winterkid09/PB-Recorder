# Changelog

What changes for players, newest first. The format is [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the
versions follow [semantic versioning](https://semver.org).

## [1.0.0] - unreleased

The first public release.

### Added

- Records your runs in the background and saves a video of personal bests, or only of medals, Top 10 or world records.
- Recording with H.264, H.265 or AV1 on the graphics card, or PyroWave, into memory first.
- Automatic resolution, frame rate, bitrate, encoder and memory buffer, which take the map's length into account.
- Re-encoding to MP4 within a file size, with a prediction of the number of files and their quality.
- File names that say what each video is: `Src00` for the source recording, `Enc01` and up for its re-encodes, then the encoder.
  Every one is different, so nothing is written over.
- A History tab with every recording and its re-encodes: make another, switch, cancel, try again, delete. Each run shows its
  title card, and a slideshow of the run while the mouse is over it.
- Which source recordings to discard, when to discard a recording early, and the audio codec (MP3, Opus or AAC).
- A Debug tab with the recorder's state, the last error and the log; its button turns yellow or red when something is wrong.
- A map intro in front of re-encodes.
- A menu that is dragged by the strip along its top, stays where you leave it and shrinks to that strip. The recorder's status
  can be dragged too while the cursor is shown.
- A choice when the game is closed during a re-encode: finish it first, close now or go back.
