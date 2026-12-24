// The Recorder tab: what a recording is made with (size, frame rate, bitrate, audio, encoder, memory buffer) and what Auto picks.

// The fixed tier heights presets are generated from, largest first (16:9 convention); a base size's own height is
// always included too, even when it isn't one of these.
const array<int> kPresetHeights = {2160, 1440, 1080, 900, 720, 540};

// An even width for `h` at base's own literal aspect ratio (baseW x baseH).
int ScaledWidth(int h, int baseW, int baseH)
{
    int w = int(Math::floor(double(h) * double(baseW) / double(baseH) + 0.5));
    return w - w % 2;
}

// The preset sizes at or under base WxH, in its own literal aspect ratio: baseH itself (labelled with its real size)
// first, then every fixed tier height below it (each width computed from base's own ratio, never guessed from a
// nearest standard ratio). Largest first; nothing when base is unknown.
void GeneratePresets(int baseW, int baseH, array<int> &out outW, array<int> &out outH, array<string> &out outNames)
{
    outW.resize(0);
    outH.resize(0);
    outNames.resize(0);
    if (baseW <= 0 || baseH <= 0) return;
    outW.insertLast(baseW);
    outH.insertLast(baseH);
    outNames.insertLast("" + baseH + "p (" + baseW + "x" + baseH + ")");
    for (uint i = 0; i < kPresetHeights.length(); i++)
    {
        int h = kPresetHeights[i];
        if (h >= baseH) continue;
        int w = ScaledWidth(h, baseW, baseH);
        outW.insertLast(w);
        outH.insertLast(h);
        outNames.insertLast("" + h + "p (" + w + "x" + h + ")");
    }
}

int MegabitsFor(int w, int h, int rate, bool asPyrowave)
{
    double factor = asPyrowave ? kPyrowaveAutoFactor : kEncoderFactors[codec];
    double depth = asPyrowave ? 1.0 : kColorDepthMultipliers[codec];
    double mbps = double(w) * double(h) * double(rate) * kQualityFactor * factor * depth / 1000000.0;
    return Clamp(int(Math::ceil(mbps)), 1, asPyrowave ? kMaxPyrowaveBitrate : kMaxBitrate);
}

int AutoMegabits()
{
    return MegabitsFor(width, height, fps.value, pyrowave);
}

// Every path that can change the chosen frame rate or picture size calls this afterwards, whatever changed it: the player
// dragging the Recorder tab's own controls, Auto following the game's resolution or Frame Rate Limit, the recorder
// lowering either one on its own, or the game's settings simply changing underneath.
void RefreshAutoBitrate()
{
    if (autoBitrate.on) bitrate.Set(AutoMegabits());
}

// The game's own resolution: GameUserSettings.ini's ResolutionSizeX/Y first (never the OS/monitor), the live window
// size if that fails.
bool GameResolution(int &out w, int &out h)
{
    if (Recording::GameUserSettingsResolution(w, h)) return true;
    return Recording::GameSize(w, h);
}

// The game's own frame rate ceiling: its Frame Rate Limit (GameUserSettings.ini) if it is capped, else the monitor's
// refresh rate, else unknown (0; fpsCeilingSource says which). Never the live rendered FPS.
void UpdateFpsCeiling()
{
    int limit = 0;
    if (Recording::GameUserSettingsFps(limit) && limit > 0)
    {
        fpsCeiling = limit;
        fpsCeilingSource = 1;
        return;
    }
    int hertz = 0;
    if (Recording::DisplayRefreshRate(hertz) && hertz > 0)
    {
        fpsCeiling = hertz;
        fpsCeilingSource = 2;
        return;
    }
    fpsCeiling = 0;
    fpsCeilingSource = 0;
}

// Where the chosen size is in the preset list, or -1.
int PresetIndex()
{
    for (uint i = 0; i < presetW.length(); i++)
        if (presetW[i] == width && presetH[i] == height) return int(i);
    return -1;
}

// Fills the Resolution dropdown with every preset at or under the game's own size; keeps the current selection when
// it is still listed, else falls back to the largest preset (there is no "Custom" entry: every choice is a preset).
// The game's own resolution may be unknown (ini unreadable, no visible window yet): falls back to the previously
// chosen size, or 1080p, so the dropdown is never left with zero options.
void FillPresets()
{
    int baseW = gameW > 0 ? gameW : (width > 0 ? width : 1920);
    int baseH = gameH > 0 ? gameH : (height > 0 ? height : 1080);
    GeneratePresets(baseW, baseH, presetW, presetH, presetNames);
    preset.ClearOptions();
    for (uint i = 0; i < presetNames.length(); i++) preset.AddOption(presetNames[i]);
    int at = PresetIndex();
    if (at < 0 && presetW.length() > 0)
    {
        width = presetW[0];
        height = presetH[0];
        at = 0;
    }
    preset.selected = at >= 0 ? at : 0;
}

// What a long map holds the Auto frame rate and resolution to (0: nothing), for PyroWave picked by hand: its recording
// would not fit in memory otherwise. An Auto encoder leaves PyroWave instead (AutoWantsPyrowave), and the others take so
// little that length hardly matters.
int longMapFps = 0, longMapH = 0;
int longMapStep = 0;                // how far down the steps below that is
const int kLongMapFps = 60;         // Auto goes no lower for length than this,
const int kLongMapHeight = 720;     // nor than this

string LongMapNote()
{
    return " Lowered on this map: a recording of up to " + Clock(int(expectedLength)) + " would not fit in memory.";
}

// Works out the two limits above: the frame rate goes down first, to another whole division of its own, then the picture.
// True when they changed.
bool RefreshLongMap()
{
    int top = fpsCeilingSource != 0 ? Clamp(fpsCeiling, kMinFps, kMaxFps) : fps.value;
    int baseW = width, baseH = height;
    if (autoRes.on) AutoSize(baseW, baseH);
    array<int> rates = {autoFps.on ? top : fps.value};
    array<int> ws = {baseW}, hs = {baseH};
    if (autoFps.on)
        for (int k = 2; top / k >= kLongMapFps; k++)
            if (top % k == 0)
            {
                rates.insertLast(top / k);
                ws.insertLast(baseW);
                hs.insertLast(baseH);
            }
    if (autoRes.on)
        for (uint i = 0; i < presetH.length(); i++)
            if (presetH[i] < baseH && presetH[i] >= kLongMapHeight)
            {
                rates.insertLast(rates[rates.length() - 1]);
                ws.insertLast(presetW[i]);
                hs.insertLast(presetH[i]);
            }
    int step = 0;
    if (expectedLength > 0 && pyrowave && !autoEncoder.on && autoBitrate.on && usableGiB >= 0)
        for (step = 0; step < int(rates.length()) - 1; step++)
        {
            double need = RecordingGiB(MegabitsFor(ws[step], hs[step], rates[step], true), expectedLength);
            if (need * (step < longMapStep ? kLongMapRoom : 1.0) <= usableGiB) break;
        }
    longMapStep = step;
    int heldFps = rates[step] < rates[0] ? rates[step] : 0, heldH = hs[step] < hs[0] ? hs[step] : 0;
    if (heldFps == longMapFps && heldH == longMapH) return false;
    longMapFps = heldFps;
    longMapH = heldH;
    return true;
}

// Resolution (i): a short, static-looking phrase with the live resolution folded in.
string ResolutionTooltip()
{
    if (gameW <= 0 || gameH <= 0) return "Auto uses your active game resolution.";
    return "Auto uses your active game resolution. (" + gameW + "x" + gameH + ")" + (longMapH > 0 ? LongMapNote() : "");
}

// Auto's resolution target: the game's own size capped at 1080p, in its own aspect ratio (from the already-filled
// preset list, which always has the game's own size at [0] and, when it is taller than 1080p, a 1080p-tier entry).
void AutoSize(int &out w, int &out h)
{
    w = presetW.length() > 0 ? presetW[0] : width;
    h = presetH.length() > 0 ? presetH[0] : height;
    for (uint i = 1; i < presetH.length(); i++)
        if (presetH[i] == 1080) { w = presetW[i]; h = presetH[i]; break; }
}

void RefreshAutoResolution()
{
    if (!autoRes.on || presetW.length() == 0) return;
    int w = 0, h = 0;
    AutoSize(w, h);
    for (uint i = 0; i < presetH.length(); i++)     // a long map holds it lower
        if (longMapH > 0 && longMapH < h && presetH[i] == longMapH) { w = presetW[i]; h = presetH[i]; break; }
    if (w == width && h == height) return;
    width = w;
    height = h;
    preset.selected = PresetIndex() >= 0 ? PresetIndex() : 0;
    RefreshAutoBitrate();
}

int lastGameW = -1, lastGameH = -1;     // what the preset list and (i) were last generated for

// Re-reads the game's own resolution and, only when it actually changed, refills the preset list, applies Auto and
// refreshes the (i). Rebuilding the dropdown's options every poll (even unchanged) was closing any dropdown the
// player had open and knocking focus out of any text box they were typing in across the whole window.
void RefreshResolution()
{
    int w = 0, h = 0;
    if (!GameResolution(w, h)) return;      // a failed read (file mid-write, no window yet) must not look like 0x0
    if (w == lastGameW && h == lastGameH) return;
    lastGameW = gameW = w;
    lastGameH = gameH = h;
    FillPresets();
    RefreshAutoResolution();
    RefreshAutoBitrate();      // FillPresets can itself change width/height (falling back to a listed preset)
    resolutionInfo.SetTooltip(ResolutionTooltip());
}

string lastFpsTooltip;

// Frame rate (i): explains which of the two rules Auto is using right now, or that neither could be determined.
string FpsTooltip()
{
    string basis = fpsCeilingSource == 1 ? ("Using the game's Frame Rate Limit of " + fpsCeiling + " fps.")
                 : fpsCeilingSource == 2 ? ("Using the monitor refresh rate of " + fpsCeiling + " Hz.")
                 : "The game's Frame Rate Limit and the monitor's refresh rate could not be determined.";
    string ladder = "" + kFpsLadder[0];
    for (uint i = 1; i < kFpsLadder.length(); i++) ladder += " > " + kFpsLadder[i];
    return "30 to 600 fps; the video is constant frame rate, so a slow game repeats frames. " + basis
        + " When the recorder cannot keep up it steps down " + ladder + ", then the resolution."
        + (longMapFps > 0 ? LongMapNote() : "");
}

// Re-reads the game's frame rate ceiling, clamps the slider's effective range to it (every value stays selectable up
// to 600, just hidden above the ceiling), applies Auto if it is on (falling back to 60 and logging it if the ceiling
// is unknown), and refreshes the (i) tooltip only when its text actually changed (SetTooltip every poll, even with
// identical text, was enough to flicker tooltips and disrupt open dropdowns/focused text boxes across the window).
void RefreshFpsCeiling()
{
    UpdateFpsCeiling();
    int top = fpsCeilingSource != 0 ? Clamp(fpsCeiling, kMinFps, kMaxFps) : kMaxFps;
    if (fps.hi != top) fps.SetRange(top);
    if (autoFps.on)
    {
        if (fpsCeilingSource != 0)
        {
            int target = longMapFps > 0 && longMapFps < top ? longMapFps : top;     // (a long map holds it lower)
            if (fps.value != target) fps.Set(target);
        }
        else
        {
            autoFps.Set(false);
            if (fps.value != 60) fps.Set(60);
            Log::Error("Auto frame rate could not determine the game's Frame Rate Limit or the monitor's refresh rate; set to 60 fps.");
        }
    }
    RefreshAutoBitrate();      // the ceiling's own SetRange/Set above can change fps.value even when not Auto
    string tip = FpsTooltip();
    if (tip != lastFpsTooltip)
    {
        lastFpsTooltip = tip;
        fpsInfo.SetTooltip(tip);
    }
}

// H.265 is only encoded by the graphics card: the re-encoder's list has no H.265 Software entry.
int CodecOfKey(const string &in key)
{
    if (key.findFirst("h265") == 0) return 1;
    if (key.findFirst("av1") == 0) return 2;
    return 0;
}

bool HardwareOfKey(const string &in key)
{
    return key == "h264-hw" || key == "h265-hw" || key == "av1-hw";
}

// The capture codec and PyroWave flag follow the Video Encoder choice. The recorder has no software encoders: every
// non-PyroWave choice requires the graphics card's encoder (Recording::Enable fails clearly if it isn't there).
void ApplyEncoder()
{
    string key = kEncoderKeys[encoder];
    pyrowave = key == "pyrowave";
    if (!pyrowave) codec = key == "h265" ? 1 : key == "av1" ? 2 : 0;
}

// PyroWave is the lightest on the game but writes so much that it needs a big memory buffer: Auto takes it from this many
// GiB, and once taken keeps it down to the lower number, so memory use near the limit doesn't switch it back and forth.
const double kPyrowaveBufferGiB = 16.0;
const double kPyrowaveKeepGiB = 12.0;
// The host starts moving a recording to disk at this memory use (MemoryLow in its native_capture.hpp), whatever the
// ceiling setting says.
const int kSpillPercent = 85;

// The GiB the recording really can hold in memory: what is free under the memory ceiling (or where the host starts
// writing to disk, if lower), and no more than the buffer the player set by hand.
double UsableBufferGiB(double total, double available, bool autoBuffer, int tenths)
{
    int percent = MemoryCeilingPercent < kSpillPercent ? MemoryCeilingPercent : kSpillPercent;
    double usable = total * double(percent) / 100.0 - (total - available);
    if (!autoBuffer && double(tenths) / 10.0 < usable) usable = double(tenths) / 10.0;
    return usable;
}

// The longest a recording on this map is expected to get, in seconds: the slowest run "Save when" still keeps
// (Recording::ExpectedSeconds) with the countdown and results; 0 when nothing tells, and at the main menu.
double expectedLength = 0;
// The memory a recording could take as last read between attempts: during one, its own buffer would count as in use.
double usableGiB = -1;

void ReadUsableMemory()
{
    double total = 0, available = 0;
    if (usableGiB >= 0 && Recording::State() == "recording") return;
    if (Recording::Memory(total, available)) usableGiB = UsableBufferGiB(total, available, autoBuffer.on, buffer.value);
}

// The GiB a recording of `seconds` takes at this many Mbps, sound included.
double RecordingGiB(int megabits, double seconds)
{
    return (double(megabits) * 1000.0 + double(audioKbps)) * 1000.0 / 8.0 * seconds / 1073741824.0;
}

// Memory use moves a little all the time: a choice given up for a long map is only taken back with this much room to spare.
const double kLongMapRoom = 1.15;

// Whether Auto may take PyroWave. Only with Re-encode after run on, since ordinary players can't open a PyroWave file,
// and not at a bitrate set by hand for the other encoders, nor on a map so long that its recording would not fit in memory.
bool AutoWantsPyrowave()
{
    if (!ReencodeAfterRun || (!autoBitrate.on && bitrate.value < kMaxBitrate)) return false;
    ReadUsableMemory();
    if (usableGiB < (pyrowave ? kPyrowaveKeepGiB : kPyrowaveBufferGiB)) return false;
    int megabits = autoBitrate.on ? MegabitsFor(width, height, fps.value, true) : bitrate.value;
    return RecordingGiB(megabits, expectedLength) * (pyrowave ? 1.0 : kLongMapRoom) <= usableGiB;
}

// Auto's choice: PyroWave when there is memory for it and it works here (Vulkan, its library and the graphics card), else
// the first of AV1, H.265, H.264 (in that order) whose hardware encoder actually works at the chosen picture and rate. Falls back to H.264 (erroring clearly on Enable) if none does. The host tries the
// card in the background, so its first answer for a new picture or rate is provisional: see RefreshAutoCodecs.
int AutoEncoderIndex()
{
    if (AutoWantsPyrowave() && Recording::HardwareEncoderSupported(width, height, fps.value, "pyrowave"))
        return kEncoderKeys.find("pyrowave");
    const array<string> order = {"av1", "h265", "h264"};
    for (uint i = 0; i < order.length(); i++)
        if (Recording::HardwareEncoderSupported(width, height, fps.value, order[i]))
            return kEncoderKeys.find(order[i]);
    return kEncoderKeys.find("h264");
}

// True when it picked another encoder. PyroWave from the last session is kept for the first seconds: the host says no
// until it has tried it, and leaving it would also cut a high bitrate set by hand to the other encoders' limit.
float sinceLaunch = 0;

// For the log: what Auto's choice between PyroWave and the others went by.
string AutoEncoderReason()
{
    if (!ReencodeAfterRun) return "Re-encode after run is off";
    if (AutoWantsPyrowave() && !Recording::HardwareEncoderSupported(width, height, fps.value, "pyrowave"))
        return "PyroWave did not start here, or is still being tried";
    if (usableGiB < 0) return "";
    string reason = Megabytes(usableGiB) + " GB of memory is free for a recording";
    if (expectedLength > 0)
        reason += "; with PyroWave, one on this map may take " + Megabytes(RecordingGiB(MegabitsFor(width, height, fps.value, true), expectedLength)) + " GB";
    return reason;
}

bool RefreshAutoEncoder()
{
    if (!autoEncoder.on) return false;
    int at = AutoEncoderIndex();
    if (at == encoder || (pyrowave && sinceLaunch < 3.0f)) return false;
    const string reason = AutoEncoderReason();
    Log::Info("Auto video encoder: " + kEncoderNames[encoder] + " to " + kEncoderNames[at] + " from the next recording"
              + (reason != "" ? " (" + reason + ")" : ""));
    encoder = at;
    encoderBox.selected = encoder;
    ApplyEncoder();
    return true;
}

double BufferMinutes(int tenths, double mbps)
{
    return mbps > 0 ? double(tenths) * 1073741824.0 / 10.0 * 8.0 / (mbps * 1000000.0 * 60.0) : 0;
}

// The GiB of total system memory the ceiling setting allows in use at once.
double MemoryCeilingGiB()
{
    return memoryTotal * double(MemoryCeilingPercent) / 100.0;
}

// Pure in its own total/available, like the old 5%-reserve version, but against the ceiling setting instead of a
// fixed 95%.
bool BufferWarning(int tenths, double total, double available)
{
    return total - available + double(tenths) / 10.0 >= total * double(MemoryCeilingPercent) / 100.0;
}

// A single phrase, no extra fluff: how long the buffer prevents disk writes at the current bitrate.
string MemoryTooltip()
{
    if (!memoryValid) return "Unable to read system memory; recording cannot start.";
    int minutes10 = int(Math::floor(BufferMinutes(buffer.value, double(bitrate.value) + double(audioKbps) / 1000.0) * 10.0));
    return "Prevents disk writes until total system memory usage exceeds " + MemoryCeilingPercent
        + "% (roughly " + (minutes10 / 10) + "." + (minutes10 % 10) + " minutes at the current bitrate).";
}

void ShowMemoryTooltip()
{
    string text = MemoryTooltip();
    if (text == memoryText) return;
    memoryText = text;
    memoryInfo.SetTooltip(text);
}

void UpdateMemory()
{
    memoryValid = Recording::Memory(memoryTotal, memoryAvailable);
    if (memoryValid)
    {
        int top = int(Math::ceil(memoryTotal)) * 10;
        if (buffer.hi != top) buffer.SetRange(top);
        if (autoBuffer.on)
        {
            double allowed = MemoryCeilingGiB() - (memoryTotal - memoryAvailable);
            if (allowed < 1.0) allowed = 1.0;
            int wanted = Clamp(int(Math::floor(allowed * 10.0 + 0.5)), 1, buffer.hi);
            if (wanted != buffer.value) buffer.Set(wanted);
        }
    }
    int band = !memoryValid || BufferWarning(buffer.value, memoryTotal, memoryAvailable) ? 1 : 0;
    if (band != memoryBand)
    {
        memoryBand = band;
        if (band == 1) buffer.slider.SetColor(1.0f, 0.85f, 0.2f, 1.0f);
        else buffer.slider.SetColor(0.55f, 0.85f, 0.0f, 1.0f);
    }
}

// The frame rates a re-encode of a recording at this rate may use: the recording's divided by a whole number, never
// under 24 (a recording slower than that has only its own rate). Lowest first, as the slider lists them.
array<int> FpsChoices(int recordingFps)
{
    array<int> choices;
    for (int k = recordingFps; k >= 1; k--)
        if (recordingFps % k == 0 && (recordingFps / k >= kMinReFps || k == 1))
            choices.insertLast(recordingFps / k);
    return choices;
}

// The bitrate ceiling is higher for PyroWave; applied whenever the Video Encoder choice changes.
void UpdateBitrateRange()
{
    bitrate.SetRange(pyrowave ? kMaxPyrowaveBitrate : kMaxBitrate);
    RefreshAutoBitrate();
}

// The recorder lowered the selected frame rate or resolution because it could not keep up: the new value becomes the
// setting, shown here and stored (Auto is unchecked, same as any other manual-feeling override, so it does not
// immediately raise it straight back up); settings are sent back on the next Changed() delay. Never raised again by
// itself.
void TakeLoweredFpsAndSize()
{
    int newFps = 0;
    if (Recording::LoweredFps(newFps))
    {
        fps.Set(newFps);
        autoFps.Set(false);
        RefreshAutoBitrate();
        Save();
        Changed();
    }
    int w = 0, h = 0;
    if (Recording::LoweredSize(w, h))
    {
        width = w;
        height = h;
        FillPresets();
        autoRes.Set(false);
        RefreshAutoBitrate();
        Save();
        Changed();
    }
}

void BuildRecorderTab()
{
    controls.AddLine();         // under the tab buttons, above the Auto column's heading
    controls.NewRow();
    @resolutionInfo = RowStart("Resolution", ResolutionTooltip());
    @preset = controls.AddDropdown(kControlWidth);
    StyleDropdown(preset);
    FillPresets();
    autoRes.Create();
    controls.NewRow();
    @fpsInfo = RowStart("Frame rate", "");
    fps.Create(controls, kMinFps, kMaxFps, kMaxFps, 1, LoadInt("fps", 60), "fps");
    autoFps.Create();
    controls.NewRow();
    RowStart("Video bitrate", "The constant video bit rate (video + audio together use roughly this plus the audio bitrate).");
    int maxBitrate = pyrowave ? kMaxPyrowaveBitrate : kMaxBitrate;
    bitrate.Create(controls, 1, maxBitrate, maxBitrate, 1, LoadInt("bitrate", 20), "Mbps");
    autoBitrate.Create();
    controls.NewRow();
    @audioInfo = RowStart("Audio options", "");
    @audioBox = controls.AddDropdown(kAudioKbpsWidth);
    StyleDropdown(audioBox);
    @audioCodecBox = controls.AddDropdown(kAudioCodecWidth);
    audioCodecBox.SetGapBefore(kAudioGap);
    StyleDropdown(audioCodecBox);
    for (uint i = 0; i < kAudioCodecNames.length(); i++) audioCodecBox.AddOption(kAudioCodecNames[i]);
    audioCodecBox.selected = audioCodec;
    FillAudio();
    autoAudio.Create();
    controls.NewRow();
    RowStart("Video Encoder", "PyroWave (EXTREMELY high bitrate, fastest)\nH.264 (high bitrate)\nH.265 (medium bitrate)\n"
                              "AV1 (lowest bitrate, slowest)\n"
                              "Auto uses PyroWave when 16 GB of memory is free for the buffer, Vulkan works and Re-encode after "
                              "run is on, unless a recording on this map could be too long for the memory; otherwise AV1, then H.265, then H.264.");
    @encoderBox = controls.AddDropdown(kControlWidth);
    StyleDropdown(encoderBox);
    for (uint i = 0; i < kEncoderNames.length(); i++) encoderBox.AddOption(kEncoderNames[i]);
    encoderBox.selected = encoder;
    autoEncoder.Create();
    controls.NewRow();
    @memoryInfo = RowStart("Memory buffer", "");
    memoryValid = Recording::Memory(memoryTotal, memoryAvailable);
    int maxBuffer = memoryValid ? int(Math::ceil(memoryTotal)) * 10 : 10;
    buffer.Create(controls, 1, maxBuffer, maxBuffer, 1, LoadInt("buffer_gb10", 20), "GB");
    buffer.tenths = true;
    buffer.shown = "";
    buffer.Show();
    autoBuffer.Create();
    UpdateMemory();
    ShowMemoryTooltip();
    controls.NewRow();

    int saveAt = Clamp(kSaveKeys.find(saveKey), 0, int(kSaveKeys.length()) - 1);
    @saveInfo = RowStart("Output criteria", kSaveTips[saveAt]);
    @saveBox = controls.AddDropdown(kControlWidth);
    StyleDropdown(saveBox);
    for (uint i = 0; i < kSaveNames.length(); i++) saveBox.AddOption(kSaveNames[i]);
    saveBox.selected = saveAt;
    @saveIcon = AddAchievementIcon(kSaveKeys[saveAt], 24);
    saveIcon.SetHeightOf(saveBox);
    controls.NewRow();

    controls.AddLine();
    controls.NewRow();
    BuildKeepSourceOptions();
    controls.AddLine();
    controls.NewRow();
    BuildStopOptions();
    bottomRows.insertLast(BottomRow());
}

void UpdateRecorderTab(float dt)
{
    int did = autoRes.Read(preset.Changed() && preset.selected >= 0 && preset.selected < int(presetW.length()));
    if (did == kPicked)
    {
        width = presetW[preset.selected];
        height = presetH[preset.selected];
    }
    else if (did == kAutoClicked) RefreshAutoResolution();
    if (did != kNothing)
    {
        RefreshAutoBitrate();
        Changed();
    }

    did = autoFps.Read(fps.Poll());
    if (did == kAutoClicked && autoFps.on) RefreshFpsCeiling();
    if (did != kNothing)
    {
        RefreshAutoBitrate();
        Changed();
    }

    did = autoBitrate.Read(bitrate.Poll());
    if (did == kAutoClicked) RefreshAutoBitrate();
    if (did != kNothing) Changed();

    // One Auto box for the bitrate and the codec: picking either by hand keeps the other as it is.
    const bool codecPicked = audioCodecBox.Changed();
    did = autoAudio.Read(audioBox.Changed() || codecPicked);
    if (did == kPicked)
    {
        audioKbps = audioListed[Clamp(audioBox.selected, 0, int(audioListed.length()) - 1)];
        audioCodec = Clamp(audioCodecBox.selected, 0, int(kAudioCodecKeys.length()) - 1);
    }
    else if (did == kAutoClicked && autoAudio.on)
    {
        audioKbps = kDefaultAudioKbps;
        audioCodec = 0;
        audioCodecBox.selected = 0;
    }
    if (did != kNothing)
    {
        FillAudio();        // AAC doesn't make every bitrate
        FillReAudio();      // a re-encode never has more audio than the recording
        Changed();
    }

    did = autoEncoder.Read(encoderBox.Changed());
    if (did == kPicked)
    {
        encoder = Clamp(encoderBox.selected, 0, int(kEncoderKeys.length()) - 1);
        ApplyEncoder();
    }
    else if (did == kAutoClicked && autoEncoder.on)
    {
        RefreshAutoEncoder();
        encoderBox.selected = encoder;
    }
    if (did != kNothing)
    {
        UpdateBitrateRange();
        Changed();
    }

    if (autoBuffer.Read(buffer.Poll()) != kNothing)
    {
        UpdateMemory();
        Changed();
    }

    if (saveBox.Changed())
    {
        int i = Clamp(saveBox.selected, 0, int(kSaveKeys.length()) - 1);
        saveKey = kSaveKeys[i];
        saveInfo.SetTooltip(kSaveTips[i]);
        saveIcon.path = AchievementPicture(saveKey);
        Changed();
    }

    UpdateKeepSourceOptions();
    UpdateStopOptions(dt);
}
