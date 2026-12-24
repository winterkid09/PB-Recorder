// Fixed choices, limits and texts used by more than one part of the plugin.

// The names on the Recorder and Re-encoder tabs' setting rows: as wide as the longest ("Memory buffer"). The title above them is
// as wide (with an invisible (i) in front of it), so the tab buttons start where the controls do.
const float kRowLabelWidth = 178;
// Every setting's control is this wide: a dropdown by itself, or a number box, its unit and a slider together.
const float kControlWidth = 220;
const float kEntryWidth = 66;       // a number box
const float kUnitWidth = 46;        // the unit after it ("Mbps"): a column of its own
const string kFont = "/Game/UI/Fonts/CocogoosePro.CocogoosePro";
const float kArrowSize = 20;        // the arrow of a section's heading
const float kGap = 8;               // between the pieces of a control
const float kRowGap = 14;           // between the parts of a row (the plugin manager's own)
const float kRowHeight = 32;        // every setting row, whatever its control: a little taller than a number box, the tallest
const float kRowSpace = 3;          // between those rows
// "Audio options" has two dropdowns in that width: the bitrate and the codec.
const float kAudioKbpsWidth = 122, kAudioGap = 4, kAudioCodecWidth = kControlWidth - kAudioKbpsWidth - kAudioGap;
const float kInfoSize = 18;         // the (i) in front of a row
const float kSliderWidth = kControlWidth - kEntryWidth - kUnitWidth - 2 * kGap;     // the slider beside them, on every page
const int kMaxWidth = 7680;
const int kMaxHeight = 4320;
const int kMinFps = 30;
const int kMaxFps = 600;
// The recorder's own fallback ladder when it cannot keep up: frame rate first (down to 60), then resolution (see
// Recording::LoweredFps/LoweredSize); listed here only so the Frame rate (i) can explain it.
const array<int> kFpsLadder = {600, 480, 360, 300, 240, 200, 120, 90, 60};
// A re-encode is at most 95 VMAF; the floor it may fall to before the file is cut into more is chosen from 60 to 95.
const int kMinVmaf = 60;
const int kMaxVmaf = 95;
const int kDefaultMinVmaf = 90;
// The size prediction is for a run length picked on a log scale from 1 second to 3 hours: seconds = 10800 ^ position.
const double kPreviewShortest = 1.0;
const double kPreviewSpan = 10800.0;
const int kPreviewDefault = 441;    // per mille of the slider: a minute
// The prediction's fixed width, less than a settings row's: the window keeps its size while the slider moves.
const float kPreviewWidth = 420;
// A recording is longer than its run: the countdown before it (1 s) and at least 4 s of results after it.
const double kPreviewExtraSeconds = 5.0;
const int kMaxBitrate = 150;
const int kMaxPyrowaveBitrate = 2000;
const int kMaxFileMb = 100000;
// Auto bitrate: width x height x fps x kQualityFactor x the codec's encoder factor x colour depth multiplier, in Mbps.
const double kQualityFactor = 0.15;
const double kPyrowaveAutoFactor = 8.0;
const array<string> kCodecKeys = {"h264", "h265", "av1"};
// The graphics card's encoders; the recorder has no software encoders, so these are always the hardware factors.
// (AV1's makes up for the graphics card's fastest step, which recordings use: it takes 11% more bits for the same quality.)
const array<double> kEncoderFactors = {0.75, 0.46, 0.444};
// 8-bit for H.264; 10-bit for H.265 and AV1, as the host records them.
const array<double> kColorDepthMultipliers = {1.0, 1.25, 1.25};
// PyroWave is available as a decoded source only; the Video Re-encoder list below deliberately omits it (index 0).
const array<string> kEncoderKeys = {"pyrowave", "h264", "h265", "av1"};
const array<string> kEncoderNames = {"PyroWave", "H.264 (AVC)", "H.265 (HEVC)", "AV1"};
// The re-encoder's own choice, independent of the recording's: it still has a hardware/software choice per codec
// (H.265 hardware only), unlike the recorder (see ApplyEncoder/kEncoderKeys above).
const array<string> kReencoderKeys = {"h264-hw", "h264-sw", "h265-hw", "av1-hw", "av1-sw"};
const array<string> kReencoderNames = {
    "(GPU) H.264 (AVC)",
    "(CPU) H.264 (AVC)",
    "(GPU) H.265 (HEVC)",
    "(GPU) AV1",
    "(CPU) AV1"};
const array<string> kReencoderTips = {
    "Very Fast, Fair Quality, Poor Compression",
    "Moderate Speed, Good Quality, Poor Compression",
    "Fast, Good Quality / Very Good Quality, Moderate Compression",
    "Fast, Very Good Quality, High Compression",
    "Very Slow, Excellent Quality, Very High Compression"};
// Auto's choice: the first of these that works at the re-encode's picture and rate. (CPU) AV1 needs about half the bits of
// (GPU) AV1 for the same quality, and works on every computer up to kMaxCpuAv1Fps; the others need the graphics card's encoder.
const array<string> kAutoReencoderKeys = {"av1-sw", "av1-hw", "h265-hw", "h264-hw"};
const int kMaxCpuAv1Fps = 480;
const float kApplyDelay = 0.4f;
// "Discard source recording when": the best a run achieved, least impressive first. A size is the largest source, in megabytes,
// that is kept: a bigger one is discarded. No file reaches kKeepAll.
const array<string> kKeepKeys = {"pb", "bronze", "silver", "gold", "author", "top10", "wr"};
const array<string> kKeepNames = {"PB", "Bronze", "Silver", "Gold", "Author", "Top 10", "WR"};
const int kKeepNone = 0, kKeepAll = 999999999;
const array<int> kKeepDefaults = {1024, 1024, 1024, 1024, 1024, 10240, 102400};
const array<int> kAudioKbps = {32, 64, 96, 128, 160, 192, 256, 320};
const array<string> kAudioLabels = {"bad", "poor", "low", "standard", "good", "very good", "great", "amazing"};
const int kMinAacKbps = 96, kMaxAacKbps = 192;       // all that Windows' AAC encoder makes
const int kDefaultAudioKbps = 192;
// What makes the sound of recordings and their re-encodes. The first is Auto's, at every bitrate.
const array<string> kAudioCodecKeys = {"mp3", "opus", "aac"};
const array<string> kAudioCodecNames = {"MP3", "Opus", "AAC"};
const string kAudioCodecTip = "For recordings and their re-encodes.\nMP3: made with FLAME, plays everywhere\n"
                              "Opus: some players and editors can't read it in an MP4\n"
                              "AAC: Windows' own, plays everywhere, 96 to 192 kb/s only\nAuto: MP3 at " + kDefaultAudioKbps + " kb/s";
// A re-encode's frame rate is the recording's divided by a whole number, never under 24; Auto takes the highest up to 120.
const int kMinReFps = 24;
const int kAutoReFpsCeiling = 120;
// The graphics card's H.265 encoder takes at most 300 fps: a re-encode in it is held to that (never raised to it).
const int kMaxH265ReFps = 300;
// "Slow down re-encoder" in the setting below.
const string kSlowDownChoice = "Slow down re-encoder";

// Dropdowns: a box darker than the window, a lighter hover, and the selected option in green.
const float DROP_R = 0.0075f, DROP_G = 0.0086f, DROP_B = 0.0116f;
const float HOVER_R = 0.0232f, HOVER_G = 0.0273f, HOVER_B = 0.0382f;

const array<string> kSaveKeys = {"wr", "top10", "author", "gold", "silver", "bronze", "pb"};
const array<string> kSaveNames = {"World Record", "Top 10", "Author Medal", "Gold Medal", "Silver Medal", "Bronze Medal", "Personal Best"};
const array<string> kSaveTips = {
    "Currently exporting footage of any WR run",
    "Currently exporting footage of any Top 10 run",
    "Currently exporting footage of any PB faster than the Author Time",
    "Currently exporting footage of any PB faster than the Gold Medal threshold",
    "Currently exporting footage of any PB faster than the Silver Medal threshold",
    "Currently exporting footage of any PB faster than the Bronze Medal threshold",
    "Currently exporting footage of any PB"};
