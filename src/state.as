// The window's widgets, the plugin's settings and the current choices. Declared here because every tab reads them.

UI::FooterButton@ footer;
UI::Window@ controls;
UI::Dropdown@ preset;
Field fps, bitrate, buffer, maxMb;
// The Re-encoder tab: its own picture, frame rate, audio, codec and quality floor, each following the recording while its
// Auto box is checked, and the file length preview.
ChoiceSlider minVmaf;               // the quality range's lowest VMAF (its top is fixed at 95)
UI::Dropdown@ reResBox;
ChoiceSlider reFpsSlider;
UI::Dropdown@ reAudioBox;
AutoBox autoReRes("auto_re_res"), autoReFps("auto_re_fps"), autoReAudio("auto_re_audio"), autoReCodec("auto_re_codec"),
    autoReQuality("auto_re_quality");
UI::Image@ reResInfo;
UI::Image@ reFpsInfo;
UI::Image@ reAudioInfo;
UI::Image@ reCodecInfo;
UI::Image@ reQualityInfo;
string reResText, reFpsText, reAudioText;       // what those (i) last said, so they are set only when it changes
UI::Text@ previewResult;            // the prediction, in two lines
UI::Image@ previewInfo;            // its (i): the VMAF the prediction used
UI::Slider@ previewSlider;          // the run length it is for
int savedPreview = -1;
int previewBand = -1;
bool previewDue = true;             // a setting changed since it was worked out
int previewAt = -1;                 // the slider position it was worked out for
// Changing a dropdown's options builds the whole window again (and a slider held down at that moment jumps to 0 for a
// frame), so they are only changed when the list is: these are what each holds now.
string reResShown;
array<int> reResW, reResH;          // the sizes the resolution dropdown lists: the recording's and the tiers under it
int reWidth = 0, reHeight = 0;      // the re-encode's picture
int reFps = 60;
int reAudio = kDefaultAudioKbps;
int followW = 0, followH = 0, followFps = 0;   // the recording's picture and rate the re-encode last followed
string previewShown;
int qualityBand = -1;
AutoBox autoRes("auto_resolution"), autoBitrate("auto_bitrate"), autoFps("auto_fps"), autoAudio("auto_audio"),
    autoEncoder("auto_encoder"), autoBuffer("auto_buffer");
UI::Image@ resolutionInfo;
UI::Image@ fpsInfo;
UI::Dropdown@ encoderBox;
UI::Dropdown@ reencoderBox;
UI::Dropdown@ audioBox;
UI::Dropdown@ audioCodecBox;
UI::Image@ audioInfo;
array<int> audioListed, reAudioListed;     // the bitrates in those two dropdowns
UI::Image@ memoryInfo;
string memoryText;
double memoryTotal = 0, memoryAvailable = 0;
bool memoryValid = false;
int memoryBand = -1;
UI::Dropdown@ saveBox;
UI::Image@ saveInfo;
UI::Image@ saveIcon;                // what the Output criteria asks for, beside its dropdown
UI::Button@ closeButton;
bool open = false;

UI::Button@ settingsTab;
UI::Button@ reencodeTab;
int settingsView = -1, reencodeView = -1, historyView = -1, againView = -1, debugView = -1, shownView = -1;
// Every user's recordings (and re-encodes) folder, unless they choose another: expanded by Recording::ResolveFolder
// (the same as Recording::DefaultFolder resolves to), so the setting always starts with a real, visible place to
// save to, with no reliance on code run after the module's globals are initialised.
const string kDefaultOutputFolder = "%USERPROFILE%\\Videos\\Ballest";

// Shown on this plugin's own page of the host's Plugin Manager settings (cog icon), not in this window.
[Setting name="Output folder" description="Where recordings (and re-encodes) are saved."]
string OutputFolder = kDefaultOutputFolder;
[Setting name="Single folder mode" description="Saves every file directly in the output folder, instead of in a folder for each map. Asks whether to move the files that are already there."]
bool SingleFolderMode = false;
[Setting name="Memory usage ceiling" min=50 max=95 description="Auto's memory buffer grows until total system memory usage would reach this percentage."]
int MemoryCeilingPercent = 90;
[Setting name="Start recorder at game launch" description="Enables the recorder every time the game starts, even if it was disabled when the game last closed. It records once you enter a map. Off: the recorder stays as you last left it."]
bool StartAtLaunch = false;
[Setting hidden]
bool RecorderEnabled = false;
[Setting name="Re-encode after run" description="Re-encode every kept recording into a smaller .mp4 (always .mp4, even when the original is .mkv). The Re-encoder tab sets how."]
bool ReencodeAfterRun = true;
[Setting name="Re-encoder behavior during gameplay" choices="Pause re-encoder|Slow down re-encoder" description="What a re-encode does while a run is on. Pause waits for the run to end, then carries on. Slow down keeps going at a low priority: a software AV1 re-encode moves onto a few cores of its own and gives the game the rest."]
string ReencodeDuringGameplay = "Pause re-encoder";
[Setting name="Prefer re-encoding from memory buffer" description="Keeps the source and the fit attempts in memory when there is room; the re-encoder waits for free memory when needed. Low memory during capture falls back to spilling to disk and re-encoding from there instead of stopping the recording; the attempt itself only stops if the disk cannot keep up either. A source that is to be deleted after its re-encode (Recorder tab, Discard source recording when) stays off the disk: it is only written if that fallback happens, the re-encode fails or the game is closed before the re-encode is done. One to be kept is saved right after the run. The History tab can also save a waiting one."]
bool ReencodeFromMemory = true;
[Setting name="Map intro" description="A card with the map, its maker, your name and your time opens each re-encode, and fades out as the timer starts."]
bool MapIntro = true;
// What "Discard source recording when" replaced: read once, to carry an "off" over (LoadKeepSizes).
[Setting hidden]
bool DeleteOriginalAfterReencode = true;
bool singleFolderSeen = false;      // SingleFolderMode as it last was, to tell when the player changes it
bool askedToMove = false;           // the question about moving the existing files is on screen
string folder;                     // OutputFolder, resolved (environment variables expanded, defaulted if invalid)
int encoder = 1;                   // index into kEncoderKeys (default H.264)
int reencoder = 1;                 // index into kReencoderKeys
int codec = 0;                     // index into kCodecKeys, derived from the encoder choice
bool pyrowave = false;
int audioKbps = kDefaultAudioKbps;
int audioCodec = 0;                // index into kAudioCodecKeys
string saveKey = "pb";
array<int> keepMb = kKeepDefaults;  // by kKeepKeys
int width = 1920, height = 1080;    // the chosen preset's size
array<int> presetW, presetH;
array<string> presetNames;
int gameW = 0, gameH = 0;           // the game's own resolution (ini primary, live window fallback)
int fpsCeiling = 0;                 // the game's own frame rate ceiling (ini FrameRateLimit, else monitor Hz), 0 unknown
int fpsCeilingSource = 0;           // 0 unknown, 1 the game's Frame Rate Limit, 2 the monitor's refresh rate
int recorderEnabledIndex = -1;      // this plugin's "RecorderEnabled" setting's index, found once, for Settings::Set
// The game's own info (resolution, frame rate ceiling) needs a moment to settle before the recorder may start at
// all, not synchronously in Main() (the game window/config may not be ready yet at plugin load).
bool recorderSettled = false;
float sinceSettled = 0;
// Main()'s budget allows no retries at all, so the Encoder Auto check (real hardware-encoder enumeration, slower
// than anything else here) runs on the first Update() instead, which tolerates an occasional overrun.
bool firstUpdate = true;
float sinceChange = 0;
float sinceGame = 1;
bool dirty = false;
