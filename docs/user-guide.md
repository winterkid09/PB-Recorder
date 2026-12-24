# User guide

Everything PB Recorder does, tab by tab. For installing it and a first recording, see the [README](../README.md).

- [Turning the recorder on](#turning-the-recorder-on)
- [Recorder tab](#recorder-tab): [criteria](#output-criteria), [long maps](#long-maps-and-full-drives), [PyroWave](#pyrowave), [memory](#memory), [discarding sources](#discard-source-recording-when), [discarding a run early](#discard-the-recording-early-when)
- [Re-encoder tab](#re-encoder-tab): [during a run](#re-encoding-during-a-run), [how the size is met](#how-the-file-size-is-met), [map intro](#map-intro)
- [History tab](#history-tab)
- [Debug](#debug)
- [Files](#files)
- [When something goes wrong](#when-something-goes-wrong)

## Turning the recorder on

Open **PB recorder** in the footer (or close it with the **x** at the window's top right). The switch at the bottom right of every
tab turns the recorder on (green, **Active**) and off (red, **Inactive**). It keeps its position when the game closes. Active, the
recorder starts when you enter a map, stops the moment you return to the main menu and goes on again on the next map. Stopping,
whether with the switch or by leaving the map, discards an unfinished attempt. A re-encode already queued or running carries on.
Turn it on, wait until **Recorder** under **Debug** says it is waiting for the next attempt, then restart the attempt. A run already
underway is not partially recorded.

To have the recorder enabled at every game start, turn on **Start recorder at game launch** (off by default) on this
plugin's page in the plugin manager's settings (footer, **plugins**, then the cog). Disabling the recorder in the window then
lasts until the next launch.

**Moving things**: drag the menu by the two lines along its top; the chevron beside them shrinks it to that strip and back.
The recorder's status (its icon and "ready", "recording" and so on) can be dragged too, while the cursor is on screen. Both
stay where you leave them. **reset** beside **window position** on this plugin's page in the plugin manager puts both back.

## Recorder tab

The **Recorder** tab sets how a run is recorded: **Resolution** (every standard size at or under the game's own resolution, in its own
aspect ratio), **Frame rate** (30-600, capped to the game's own Frame Rate Limit or, failing that, the monitor's
refresh rate), **Video bitrate**, **Audio options**, **Video Encoder** and **Memory buffer**, each with its own
**Auto** checkbox and an **(i)**, and **Output criteria**. Recording is always Matroska (`.mkv`); re-encoding is
always `.mp4`. The **Video Encoder** dropdown picks what records the attempt: **PyroWave**, or **H.264/H.265/AV1**
on the graphics card; recording has no software fallback, so Enable fails clearly if the chosen codec has no
hardware encoder; Auto picks PyroWave when 16 GB of memory is free for the buffer (it then keeps it down to 12 GB),
Vulkan and the PyroWave library work, **Re-encode after run** is on and the map is not too long for it (see [Long maps](#long-maps-and-full-drives)); otherwise the first of AV1, H.265, H.264
whose hardware encoder actually works at the chosen picture and rate. Setting changes apply between
attempts, never during the current one. Auto bitrate uses an encoder factor of
0.75 for H.264, 0.46 for H.265 and 0.444 for AV1 (the recorder is hardware-only; software AV1 remains available for
the re-encoder, where it can be CPU-intensive).

### Output criteria

Save criteria are WR, Top 10, Author, Gold, Silver, Bronze or PB. Every saved run
must also be a game-accepted PB. Attempts are skipped if the recorder is not ready. WR keeps a run at or under first place
and Top 10 one at or under tenth place (any run while fewer than ten are listed), as the leaderboard stood when the
attempt started; a medal criterion also keeps a run faster than any better medal's time. The icon beside the dropdown is
the chosen one's.

If the leaderboard can't be read, the recorder keeps asking during the run. When there is still no answer at the finish, WR
and Top 10 keep a PB faster than the Author time instead (any PB on a map without one), and the **Map intro** shows the
run's time without an achievement.

### Long maps and full drives

**Long maps**: on entering a map the recorder works out how long a saved run can be: the slowest time the **Output
criteria** still keep (tenth place for Top 10, the medal's time for a medal), or your best time there if that is faster.
Without either it takes one and a half times the slowest medal time, and with no times at all nothing changes. When a
PyroWave recording of that length would not fit in memory, an Auto **Video Encoder** takes AV1, H.265 or H.264 instead.
With PyroWave picked by hand (and an Auto bitrate), an Auto **Frame rate** goes down to 60 first, then an Auto
**Resolution** to 900p or 720p. Both go back up on a shorter map, and a setting that is not on Auto is never touched.

**Drive space**: the recorder's status shows "warning" during a run when twice the recording's expected size would fill the
drive of the output folder; the log says how much is free and how much the recording may take.

### PyroWave

**PyroWave** ([upstream](https://github.com/Themaister/pyrowave)) is a capture encoder for high-throughput recording. It requires
`libpyrowave-shared-1.dll` (in the release), Vulkan and a supported GPU, and writes a private PyroWave video track in MKV. The configured video bitrate is mapped to a maximum byte budget per frame. PyroWave allows 1-2000 Mbps;
the standard encoders retain their 150 Mbps limit. Auto scales with resolution and frame rate: about 150 Mbps at
1080p60, 498 Mbps at 1080p200 and 598 Mbps at 1080p240. Higher budgets improve capture quality, not throughput, and
increase memory/disk use.
Files can be very large and ordinary
players will not decode the video without PyroWave support. **Re-encode after run** decodes that track through the
optional PyroWave library and writes a standard H.264, H.265 or AV1 MP4. It can't be picked as a
re-encode's output codec. If the library or Vulkan decoder is unavailable, the re-encode fails and the
original is kept. PyroWave input uses the same predicted-quality target, file-size search, smart splitting and length preview
as other inputs. VMAF values are model predictions, not measurements; PyroWave results do not update software-AV1
rate calibration.

### Memory

Attempts buffer up to the configured GB limit (binary GiB), spilling to disk at the limit,
at 85% system memory use, or with under 2 GB of memory free. When memory is short, the video held
so far is written out at full speed. Low memory does not discard an attempt; one is
stopped only when memory is critically short and the disk cannot empty what the
recording holds. The memory slider turns yellow when the selected buffer plus current usage reaches the **Memory
usage ceiling** (a plugin setting, 50-95%, default 90%); the (i) tooltip estimates footage duration at that ceiling.
Auto sets the buffer so usage stays under the ceiling.
The **Prefer re-encoding from memory buffer** setting (on by default) reads the source directly from RAM when there is
room. A source that **Discard source recording when** says to delete is normally never saved to a
file; only re-encoded output is written. A full memory buffer or low physical memory during capture falls back to spilling to disk and
re-encoding from there instead, same as with the setting off; the attempt itself is only stopped if the disk then
cannot keep up either. A re-encode that fails (also from low memory during the re-encode stage itself) writes a
memory-only original to disk instead of losing it, closing the game does too, and the History tab can save one that is still
waiting. A crash or a power cut loses a source that is only in memory. Windows may still page memory to disk. A source to be kept is saved right after the attempt.
Fit attempts also stay in memory; only the selected re-encoded file is written, or the best attempt so far when the game closes. The re-encoder waits for available
physical memory when needed and logs every attempt and whether it fits. If the source and fit cannot fit together while
leaving a safety reserve, re-encoding fails rather than waiting indefinitely.

### Audio options

The bitrate, and the codec that makes the sound of recordings and of every re-encode. **Auto**, the default, is MP3 at 192 kb/s:
[FLAME](https://github.com/marcoarment/flame) is an MP3 encoder made for low bitrates. Picking a bitrate, or **Opus** or **AAC**
(Windows' own), by hand turns Auto off for both. With AAC the lists offer only the 96 to 192 kb/s it makes. Some players and editors
can't read Opus in an `.mp4`.

### Discard source recording when

A click on this heading, or on the next one, shows and hides its settings.

There is a size for the best thing a run achieved: PB (without a medal time), Bronze, Silver, Gold,
Author, Top 10 and WR. After the first successful re-encode the source is deleted if it is bigger than that and kept if not.
Each size is **Always** (every source is deleted), 10 MB to 1 TB, or **Never**. The defaults are 1 GB for PB to Author, 10 GB for
Top 10 and 100 GB for WR.

- A more impressive run never has a smaller size than a less impressive one: raising one raises those after it, and lowering
  one stops at the size before it.
- Nothing is deleted without a successful re-encode, and **New re-encode** in the History tab keeps the source.
- A source is deleted only if both the sizes when the run was saved and those when its re-encode ends allow it.
- A run whose place on the leaderboard could not be read counts as WR.

### Discard the recording early when

Says when the run being recorded is dropped before it ends: its recording is thrown away, the status icon says "not
recording", and the next run is recorded as usual. A finished run is never dropped. The host log says which of
these stopped it, at what time and on which map.

- **Paused for**: the pause menu has been open this long in one go (Instantly to a day, or Never; default 10s). The timer of
  a run that counts goes on behind the menu.
- **In free-cam for**: you have been in the free camera (inspect mode) this long in one go (default 10m).
- **Not focused for**: another program has been in front of the game this long in one go (default 1m).
- **The ball dies**: a fall, also after a checkpoint, where the run goes on and could still be a PB. Off by default.
- **The timer passes**: the in-game timer is a second past a time: WR, Top 10, a medal's time, your PB or a Custom one. The
  extra second keeps a close finish from being lost. **Auto**, the default, follows the **Output criteria**:
  recording stops once the run can't be saved any more, so with Top 10 past the tenth place's time, or past your PB if that
  is faster (only personal bests are saved). A changed criterion counts from the next run. The box beside it shows the time
  in use on the map you are in. Type another there, in seconds (`83.5`) or minutes:seconds (`1:23.5`), to make it **Custom**.
  `--:--.---` means there is no limit: at the main menu, and on a map without that time, such as PB before your first finish. A WR or
  Top 10 time that can't be read from the leaderboard doesn't end a run either.

## Re-encoder tab

The **Re-encoder** tab sets what a re-encode writes, independent of the recording
settings, never larger or faster than the recording. Each row has an **Auto**
checkbox and an **(i)**; with Auto checked the row follows the Recorder tab, and
changing it by hand unchecks Auto.

- **Resolution**: the Recorder tab's list, cut to the recording's own size (scaled
  on the graphics card). Auto: the recording's resolution, or less for a long run (below).
- **Frame rate**: a slider over the recording's frame rate divided by a whole
  number, 24 or more (a 120 fps recording offers 24, 30, 40, 60 and 120). Auto:
  the highest option up to 120 fps. In (GPU) H.265 a re-encode is held to 300 fps (a
  recording above that is limited to it; a lower one is never raised).
  Auto too goes lower for a long run: once the run is over and its length known, the frame rate goes down to 60 and then
  the resolution to 900p and 720p, only as far as it takes to fit one file of **Max file size** at the quality range's
  minimum. A run too long for 720p60 is cut into files at that. **New re-encode** in the History tab uses exactly what you pick.
- **Audio bitrate**: the options up to the recording's. Auto: the recording's.
- **Output codec**: (GPU) H.264, (CPU) H.264, (GPU) H.265, (GPU) AV1 or (CPU) AV1.
  Auto: (CPU) AV1, which needs about half the bits of (GPU) AV1 for the same quality but takes longer, often more than
  the length of the run. Above 480 fps, which it can't do, Auto takes the first of (GPU) AV1, (GPU) H.265 and (GPU) H.264
  that the graphics card can encode at the re-encode's picture and rate.
- **Quality Range**: the lowest VMAF (60-95) a re-encode may drop to, shown as
  `Range: [minimum] - 95` (the top is fixed); the slider is
  red at 60-69, yellow at 70-89 and green at 90-95. Auto: 90.
- **Max file size**: the largest a re-encoded file may be. A ceiling, not a target.
- Between two lines, the prediction: `Prediction: A PB of 01:00 outputs: 1 file | 12.34MB each | 1080p60.` and a slider under it that
  sets the run length, 1 second to 3 hours (a minute to begin with). Its (i) says the VMAF the prediction reaches. The
  prediction covers 5 seconds more than the run length: the countdown (1 second) and the results (at least 4).

### Re-encoding during a run

**Pause re-encoder** queues a re-encode until the run ends, one re-encode at a
time. **Slow down re-encoder** lets it carry on during the run: a software AV1
re-encode moves onto a few whole cores of its own (a quarter of the processor's
cores) at the lowest priority and gets every core back when the run is over;
other encoders run at about half speed. A software AV1 re-encode otherwise uses
half of the cores, so the game and the recorder keep the rest. A change takes
effect at once, also for re-encodes that are already queued or paused.

### How the file size is met

With a maximum file size set, the re-encoder aims at VMAF 95 and decides in this order:

1. If the run does not fit one file at VMAF 95, the quality is lowered toward the
   minimum before it is split.
2. If it still does not fit at the minimum, it is cut into the fewest equal parts,
   N, that fit under the cap (with 2% headroom).
3. With N fixed, the quality is raised to the highest VMAF (up to 95) that still
   fits in N files.

Sizes come from a model, not a table: bitrate at VMAF 95 is a per-codec
bits-per-pixel figure (hardware AV1 < H.265 < H.264; hardware AV1 is an estimate, and
software AV1, measured on game recordings, refines its own from the re-encodes it finishes) scaled by picture size (exponent 0.9) and frame rate, and
bitrate at other VMAF values scales with `(Q / (100 - Q))^0.2`, steepest near 95. Software AV1 falls much faster, with an exponent of 1.1,
and is never planned below a fifth of its rate at 95 (about VMAF 82). Audio and about 2%
container overhead are added, and the result is divided evenly by N. It is an
estimate; the real encode fills the cap when the cap decides, so its quality is
at least the predicted VMAF.

The prediction only does arithmetic, so it follows the slider with no encoding. It turns red when the size limit is
too small for even the lowest quality in the Quality Range.

### Map intro

**Map intro** (this plugin's page in the plugin manager, on by default): every re-encode opens with a card that shows the
map's preview picture, blurred, with its name (top left), your Steam avatar and name (bottom left), the run's
achievement with its icon and time (beside you, or above you when it would meet the maker) and the map's maker (bottom right),
all in the game's own font. It fades into the recording from the first moment, picture and sound, and is gone exactly when
the timer starts, so it adds no time. Long names go on in further lines at the same size. A re-encode cut into parts has the
card in front of the first. It is gathered as a map loads, so a run recorded while the setting was off, or by an earlier
version, has no intro. A map without a preview picture gets a plain dark background, and the game's own tracks show no maker.

## History tab

**History**, at the bottom left of every tab, lists every run that still has a file, newest first, with the re-encodes made from its source recording.
It is kept across game starts, for the last 200 recordings.

- Each run shows its title card (the [map intro](#map-intro), also when that is off), the map and date, the run's time and the
  icon of the best thing the run achieved, as in **Discard source recording when**. A run in the top 10 has its place, **#2** to **#10**. A run without a card shows its first frame.
- Hold the mouse over the picture to play about 30 frames from the whole run. They are made in the background the first time the
  run is listed, never during a race, so they can take a moment.
- Runs recorded before the recorder kept track of what they achieved have no icon, and older top 10 runs a plain **10**.
- **Re-enc** is a re-encode. A file that was deleted, or never saved, is struck through. Sizes are green under 1 GB,
  orange under 10 GB and red from there on.
- **Show in folder** opens the folder the run's files are in.
- The **trash can** beside a source or re-encode deletes its file for good, after asking once. A source's is off while a
  re-encode still needs it. When the last file of a run is gone, the run leaves the list.
- Re-encodes are made one at a time. **Switch to this** on a queued one starts it now: the one under way goes back in the
  queue right behind it, and goes on from the parts and tries it had finished. **Cancel** takes a queued one out of the
  queue. Its source recording is kept.
- **New re-encode** makes another re-encode with other settings, while the source is on disk or in memory. Its button says
  **Add to queue** instead of **Start re-encode** while another one is under way: the new one waits its turn. The source is
  kept, unless an earlier re-encode still waiting was set to delete it: it is deleted after the last one.
- **Save source to disk** is there for a source that is only in memory (**Prefer re-encoding from memory buffer**).
  Once it is saved the game can be closed, and the re-encode is done at the next start.
- Each **re-encode** is queued, in progress (with how far it is), paused until the run ends, finished or failed (with the
  reason, and **Try again** while the source is there).

Re-encodes that were waiting or under way when the game closed go on at the next start. The parts of a split re-encode
that were finished are kept, and so are the finished fit attempts at the file being made: only the attempt under way is
started over.

Quitting with a re-encode under way or waiting asks first: finish it and then close the game, close now, or go back to
the game. A source that is only in memory, or still being written, is put on disk before the game closes, whether or not a
re-encode is running. When that takes a while, a small window says so.

## Debug

**Debug**, at the bottom left of every tab, shows what the recorder is doing, the last error, the versions and the log, and opens
the full log file. Its button is red while the recorder can't record or has lost the run under way, yellow when a run is recorded
but not cleanly or something else went wrong since the last run began (a save that failed, for example), and grey otherwise. A run
dropped by **Discard the recording early when** is neither.

## Files

Recordings default to your Windows Videos folder under `Ballest`, in a folder for each map, with their re-encodes beside them:

- Source: `Ballest_[map]_[time]_[player]_Src00_SW_PYW.mkv`
- Re-encodes: `Ballest_[map]_[time]_[player]_Enc01_HW_AV1.mp4`, then `Enc02`, `Enc03` and so on, one number for each re-encode of
  that run. A deleted one's number isn't used again. One cut into parts ends in `_Part1`, `_Part2`...

The last two parts say what made the file: `HW` is the graphics card's video encoder and `SW` is the processor or PyroWave, followed
by `H264`, `H265`, `AV1` or `PYW` (PyroWave). If you get the same time on a map twice, the later run has ` (2)` after the player's
name, in all its files. Nothing is ever overwritten, and videos from before these names keep the ones they have.

With **Single folder mode** on, in the plugin's settings under **Output folder**, there are no map folders: every file goes
directly into the output folder. When you switch it on or off, a question asks whether to move the files that are already
there. **Move files** takes them out of their map folders, or back into them, and removes map folders that end up empty;
**Leave them** only changes where new files go. Files of a run that is still being re-encoded follow when that is done, and a
file that another program has open moves when the game next starts. Recordings in an output folder you used earlier stay there.

An empty or relative output path (the **Output folder** setting) is resolved beneath that default folder.

## When something goes wrong

The recorder icon at the bottom left of the screen turns **blocked** (red) when the attempt in progress is not being recorded (for
example when the recorder cannot keep up and drops to a lower resolution, or is still preparing), until the next
attempt begins. It turns **degraded** (yellow) when an attempt is recorded but not cleanly: a quarter or more of
its frames were dropped or late, so the video has repeated frames and the audio glitches. When that goes on for about
4 seconds, the run is still recorded to its end, and the next one gets a lower **Frame rate** (or, at 60 fps, a lower
**Resolution**), which turns its **Auto** off. The **Video Encoder** is never changed for this. Both, and failed
saves or re-encodes, are written to **Last error** under **Debug** and the host log.
A crash may leave an `.attempt-*` file.

The chosen frame rate is not guaranteed: it depends on how fast the game draws, on the graphics card and processor having
room left, and on the disk when memory runs short. If frames are missing, try a lower frame rate or resolution first.
