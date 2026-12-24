// Starting up, the frame loop, saving the settings and turning the recorder on and off. The other parts are in src/.

void Save()
{
    Storage::Set("fps", "" + fps.value);
    Storage::Set("re_width", "" + reWidth);
    Storage::Set("re_height", "" + reHeight);
    Storage::Set("re_fps", "" + reFps);
    Storage::Set("re_audio", "" + reAudio);
    Storage::Set("minvmaf", "" + minVmaf.Value());
    Storage::Set("bitrate", "" + bitrate.value);
    Storage::Set("audio", "" + audioKbps);
    Storage::Set("audio_codec", kAudioCodecKeys[audioCodec]);
    Storage::Set("buffer_gb10", "" + buffer.value);
    Storage::Set("maxmb", "" + maxMb.value);
    Storage::Set("preset_w", "" + width);
    Storage::Set("preset_h", "" + height);
    Storage::Set("encoder", kEncoderKeys[encoder]);
    Storage::Set("reencoder", kReencoderKeys[reencoder]);
    Storage::Set("save", saveKey);
    for (uint i = 0; i < kKeepKeys.length(); i++) Storage::Set("keep_" + kKeepKeys[i], "" + keepMb[i]);
    for (uint i = 0; i < kAutoBoxes.length(); i++) kAutoBoxes[i].Save();
    Storage::Set("auto_audio_codec", autoAudio.on ? "1" : "0");     // (a box of its own before: see Main)
    SaveStopOptions();
}

// What Recording:: takes for the "Re-encoder behavior during gameplay" setting.
string DuringGameplay()
{
    return ReencodeDuringGameplay == kSlowDownChoice ? "throttle" : "pause";
}

bool Start()
{
    if (!memoryValid)
    {
        Log::Error("Cannot start recording: system memory is unavailable");
        return false;
    }
    FollowRecording();      // the re-encode is never larger or faster than the recording, even if it changed while this was closed
    // On Auto, a long run's re-encode may go down to 720p60 to fit one file: the host decides once it knows the length.
    Recording::SetReencodeFit(autoReRes.on, autoReFps.on);
    string reKey = kReencoderKeys[reencoder];
    return Recording::Enable(width, height, fps.value, bitrate.value, audioKbps, folder,
                             2, saveKey, ReencodeAfterRun ? maxMb.value : 0, ReencodeAfterRun,
                             ReencodeAfterRun, pyrowave ? "pyrowave" : kCodecKeys[codec],
                             !pyrowave, autoBitrate.on,
                             kCodecKeys[CodecOfKey(reKey)], HardwareOfKey(reKey), reWidth, reHeight, reFps,
                             reAudio, minVmaf.Value(), DuringGameplay(),
                             int(double(buffer.value) * 1024.0 / 10.0), ReencodeAfterRun && ReencodeFromMemory,
                             kAudioCodecKeys[audioCodec], kAudioCodecKeys[audioCodec]);
}

// RecorderEnabled only turns the recording thread on while in a map: off at the main menu (and until the game's own
// info has settled), paused there without losing the setting, and resumed the moment the player enters a map. The
// main thread (this Update loop, the UI, the re-encoder) stays on regardless; Recording::Disable() already lets a
// recording attempt in progress finish and save before the recording thread actually stops.
// Edge-triggered on RecorderEnabled or Race::OnTrack() changing (not retried every frame while off, same as a failed
// manual Start() previously needed another click): recorderWantedOn is the last state acted on.
// Takes the length runs on this map are expected to have, and moves what Auto lowers for it. True when anything changed.
// During an attempt too: what it changes reaches the recorder at the next one.
bool RefreshLength()
{
    double seconds = Race::OnTrack() ? Recording::ExpectedSeconds(saveKey) : 0;
    double length = seconds > 0 ? seconds + kPreviewExtraSeconds : 0;
    bool changed = length != expectedLength;
    if (changed) Log::Info(length > 0 ? "Recordings on this map are expected to be up to " + Clock(int(Math::ceil(length))) + " long"
                                      : "This map does not tell how long a recording may get");
    expectedLength = length;
    ReadUsableMemory();
    if (RefreshLongMap())
    {
        changed = true;
        if (longMapFps > 0 || longMapH > 0)
            Log::Info("Long map: recording at up to " + (longMapH > 0 ? longMapH : height) + "p, "
                      + (longMapFps > 0 ? longMapFps : fps.value) + " fps to stay in memory");
        RefreshFpsCeiling();
        RefreshAutoResolution();
        resolutionInfo.SetTooltip(ResolutionTooltip());
    }
    return changed;
}

bool recorderWantedOn = false;
void SyncRecorderState()
{
    if (!recorderSettled) return;
    bool shouldRecord = RecorderEnabled && Race::OnTrack();
    if (shouldRecord == recorderWantedOn) return;
    recorderWantedOn = shouldRecord;
    if (shouldRecord)
    {
        Log::Info("Recorder: on (a map was entered)");
        if (RefreshLength()) RefreshAutoEncoder();
        Start();
    }
    else
    {
        Log::Info("Recorder: off" + (RecorderEnabled ? " (back at the main menu; it goes on again on the next map)" : ""));
        Recording::Disable();
    }
}

// A changed setting reaches the recorder at the start of the next attempt; one being recorded is left alone.
void Changed()
{
    dirty = true;
    previewDue = true;
    sinceChange = 0;
}

// Both Auto encoder choices follow the picture and frame rate they are for, whatever changed those (the player, the
// game's settings, the recorder lowering them): asked again as soon as one changes, and once a second for the host's
// real answer (it remembers them, so asking is cheap) and the free memory. Not while a value is being dragged or typed,
// and the memory is only read between attempts (ReadUsableMemory).
int askedW = -1, askedH = -1, askedFps = -1, askedReW = -1, askedReH = -1, askedReFps = -1;
float sinceAsked = 0;
void RefreshAutoCodecs(float dt)
{
    sinceAsked += dt;
    if (sinceLaunch < 3.0f) sinceLaunch += dt;
    if (fps.slider.dragging || fps.input.focused || reFpsSlider.slider.dragging || bitrate.slider.dragging
        || bitrate.input.focused || buffer.slider.dragging || buffer.input.focused)
        return;
    if (sinceAsked < 1.0f && askedW == width && askedH == height && askedFps == fps.value
        && askedReW == reWidth && askedReH == reHeight && askedReFps == reFps)
        return;
    sinceAsked = 0;
    const bool length = RefreshLength();
    askedW = width;
    askedH = height;
    askedFps = fps.value;
    askedReW = reWidth;
    askedReH = reHeight;
    askedReFps = reFps;
    const bool recording = RefreshAutoEncoder();
    if (recording) UpdateBitrateRange();
    const bool reencode = RefreshReCodec();
    if (!recording && !reencode && !length) return;
    Changed();
}

int outputFolderIndex = -1, memoryCeilingIndex = -1;
int reencodeAfterRunIndex = -1, reencodeDuringGameplayIndex = -1, reencodeFromMemoryIndex = -1;

// Finds this plugin's own [Setting] indices by their display name, not by position (declaration-order matching
// proved unreliable). RecorderEnabled has no name= attribute, so the host shows its variable name.
void FindOwnSettings()
{
    for (uint i = 0; i < Settings::Count(); i++)
    {
        if (Settings::Plugin(i) != "pb-recorder") continue;
        string name = Settings::Name(i);
        if (name == "Output folder") outputFolderIndex = int(i);
        else if (name == "Memory usage ceiling") memoryCeilingIndex = int(i);
        else if (name == "RecorderEnabled") recorderEnabledIndex = int(i);
        else if (name == "Re-encode after run") reencodeAfterRunIndex = int(i);
        else if (name == "Re-encoder behavior during gameplay") reencodeDuringGameplayIndex = int(i);
        else if (name == "Prefer re-encoding from memory buffer") reencodeFromMemoryIndex = int(i);
    }
    // Plugins::Folder() is this plugin's own folder, exactly as installed: if its name isn't "pb-recorder" (a
    // renamed or re-cased copy), nothing above matched and every index above stays -1. The toggle still works this
    // session (see Update()); only auto-resuming across a restart and the Plugin Manager settings page are lost.
    if (recorderEnabledIndex < 0)
        Log::Warn("This plugin's folder must be named exactly \"pb-recorder\" (it is \"" + Plugins::Folder() +
                   "\"); settings won't be found or persist until it is renamed");
}

// The four re-encode toggles used to live on the Re-encoder tab (saved in Storage, all off by default). They are
// settings now (on by default): a profile that saved them keeps its choices, once; a new one gets the defaults.
void MigrateReencodeSettings()
{
    if (Storage::Get("reencode_settings_migrated", "") == "1") return;
    Storage::Set("reencode_settings_migrated", "1");
    const string none = "\x01";
    string old = Storage::Get("reencode", none);
    if (old != none && reencodeAfterRunIndex >= 0) Settings::Set(reencodeAfterRunIndex, old == "1" ? "true" : "false");
    old = Storage::Get("delete", none);
    if (old != none) DeleteOriginalAfterReencode = old == "1";      // (LoadKeepSizes takes it from there)
    old = Storage::Get("reencode_memory", none);
    if (old != none && reencodeFromMemoryIndex >= 0) Settings::Set(reencodeFromMemoryIndex, old == "1" ? "true" : "false");
    old = Storage::Get("rerun", none);
    if (old != none && reencodeDuringGameplayIndex >= 0)
        Settings::Set(reencodeDuringGameplayIndex, old == "throttle" ? kSlowDownChoice : "Pause re-encoder");
}

// "Start recorder at game launch": the same as turning the recorder on, once, as the plugin loads. SyncRecorderState
// does the rest when a map is entered; disabling the recorder afterwards lasts until the next launch.
void EnableAtLaunch()
{
    if (!StartAtLaunch || RecorderEnabled) return;
    if (recorderEnabledIndex >= 0) Settings::Set(recorderEnabledIndex, "true");
    else RecorderEnabled = true;
    Log::Info("Recorder: enabled at game launch (will start once you're in a map)");
}

void Main()
{
    FindOwnSettings();
    MigrateReencodeSettings();
    EnableAtLaunch();
    // A folder saved before it became a plugin setting (only present when explicitly changed away from its old
    // default); Storage::Has does not exist, so a sentinel default tells "never set" from "set".
    string storedFolder = Storage::Get("folder", "\x01");
    if (outputFolderIndex >= 0 && OutputFolder == kDefaultOutputFolder && storedFolder != "\x01")
        Settings::Set(outputFolderIndex, storedFolder);

    folder = Recording::ResolveFolder(OutputFolder);
    if (folder == "") folder = Recording::DefaultFolder();

    string encKey = Storage::Get("encoder", "");
    if (kEncoderKeys.find(encKey) < 0)
    {
        // Settings saved before the encoder choice became hardware-only pyrowave/h264/h265/av1.
        if (encKey.findFirst("h265") == 0) encKey = "h265";
        else if (encKey.findFirst("av1") == 0) encKey = "av1";
        else encKey = "h264";        // h264-hw, h264-sw, raw, or nothing stored (a fresh install)
    }
    encoder = Clamp(kEncoderKeys.find(encKey), 0, int(kEncoderKeys.length()) - 1);
    int storedReencoder = kReencoderKeys.find(Storage::Get("reencoder", ""));
    reencoder = storedReencoder >= 0 ? storedReencoder : 0;
    ApplyEncoder();
    int storedAudio = LoadInt("audio", kDefaultAudioKbps);
    audioKbps = kAudioKbps.find(storedAudio) >= 0 ? storedAudio : kDefaultAudioKbps;
    saveKey = Storage::Get("save", "pb");
    if (kSaveKeys.find(saveKey) < 0) saveKey = "pb";
    LoadKeepSizes();
    // A profile saved before the Re-encoder tab had Auto boxes keeps the picture, rate, audio and codec it chose (they
    // start unchecked); a new one starts with them all on.
    const string newProfile = Storage::Get("re_audio", "\x01") == "\x01" ? "1" : "0";
    for (uint i = 0; i < kAutoBoxes.length(); i++)
        kAutoBoxes[i].Load(kAutoBoxes[i].key.findFirst("auto_re_") == 0 ? newProfile : "1");
    // The codec had an Auto box of its own: the one box is only on if both were, so what was picked by hand stays.
    if (Storage::Get("auto_audio_codec", "1") == "0") autoAudio.on = false;
    audioCodec = autoAudio.on ? 0 : Clamp(kAudioCodecKeys.find(Storage::Get("audio_codec", "")), 0, int(kAudioCodecKeys.length()) - 1);

    gameW = gameH = 0;
    GameResolution(gameW, gameH);
    UpdateFpsCeiling();
    int defaultW = gameW > 0 ? gameW : 1920;
    int defaultH = gameH > 0 ? gameH : 1080;
    width = LoadInt("preset_w", defaultW);
    height = LoadInt("preset_h", defaultH);

    @footer = UI::AddFooterButton("PB recorder");
    @controls = UI::CreateWindow();
    // Centred sideways, but hung from a fixed line near the top: the tabs differ in height, and a window centred
    // up and down lands on a half pixel for one of them (its text, sliders and checkboxes then draw a pixel low). It
    // also keeps the tab buttons from jumping when the tab changes. High enough that the Recorder tab with both of its
    // sections open ends above the footer.
    controls.SetAnchor(0.5f, 0.0f);
    controls.SetOffset(0, 100);
    controls.SetPivot(0.5f, 0.0f);
    controls.SetBlocksClicks(true);
    controls.SetCornerRadius(10);        // matches the game's own card rounding
    controls.SetFont(kFont, "Semilight");
    controls.handle = true;              // dragged by the strip along its top, whose chevron shrinks it
    controls.StartHeader();
    UI::Text@ title = controls.AddText("PB Recorder", 22);
    title.SetWidth(210);
    title.SetAlign(0);
    title.SetFont(kFont, "Regular");   // bolder than the body's Semilight
    @settingsTab = controls.AddButton("Recorder");
    @reencodeTab = controls.AddButton("Re-encoder");
    // 2px smaller than the default 15.
    settingsTab.size = 13;
    reencodeTab.size = 13;
    controls.AddSpace(0);
    @closeButton = controls.AddButton("x");
    closeButton.SetSize(28, 28);
    closeButton.SetBackground(0.75f, 0.1f, 0.1f, 1);
    closeButton.SetTextColor(1, 1, 1, 1);
    closeButton.SetTooltip("Close");
    settingsView = controls.StartView();
    BuildRecorderTab();

    reencodeView = controls.StartView();
    BuildReencoderTab();

    historyView = controls.StartView();
    againView = controls.StartView();
    BuildAgainForm();

    debugView = controls.StartView();
    BuildDebugTab();

    ShowTab(settingsView);
    controls.visible = false;

    RefreshResolution();
    RefreshFpsCeiling();
    // The re-encode's own choices: Auto ones follow the recording, the others are held under it.
    reWidth = LoadInt("re_width", width);
    reHeight = LoadInt("re_height", height);
    reFps = LoadInt("re_fps", 60);
    reAudio = LoadInt("re_audio", audioKbps);
    followW = width;
    followH = height;
    followFps = fps.value;
    FillReRes();
    FillReFps();
    FillReAudio();
    ShowPreview();
    singleFolderSeen = SingleFolderMode;
    OnSettingsChanged();     // so the first frame already shows the resolved folder and memory tooltip
}

void Update(float dt)
{
    if (firstUpdate)
    {
        firstUpdate = false;
        // Re-encodes that were waiting or under way when the game last closed.
        Recording::ResumeReencodes(DuringGameplay());
        RefreshAutoEncoder();
        UpdateBitrateRange();
        RefreshReCodec();           // Auto's codec: the card is asked here, not in Main(), which has no time to spare
        ShowPreview();
    }

    TakeLoweredFpsAndSize();
    TakeMoveAnswer();

    // The game's own info (resolution, frame rate ceiling) needs a moment to settle before the recorder may start at
    // all, not synchronously in Main() (the game window/config may not be ready yet at plugin load).
    if (!recorderSettled)
    {
        sinceSettled += dt;
        if (sinceSettled >= 1.0f)
        {
            recorderSettled = true;
            RefreshResolution();
            RefreshFpsCeiling();
            Save();
        }
    }
    SyncRecorderState();

    if (footer.Clicked()) open = !open;
    if (closeButton.Clicked()) open = false;
    if (settingsTab.Clicked() && shownView != settingsView) ShowTab(settingsView);
    if (reencodeTab.Clicked() && shownView != reencodeView) ShowTab(reencodeView);
    for (uint i = 0; i < bottomRows.length(); i++)
    {
        const bool debug = bottomRows[i].debug.Clicked(), history = bottomRows[i].history.Clicked();
        if (debug && shownView != debugView) ShowDebug();
        if (history && shownView != historyView)
        {
            historyError = "";
            ShowHistory();
            break;                  // (it makes its row anew)
        }
    }

    sinceGame += dt;
    if (open && sinceGame >= 1.0f)
    {
        sinceGame = 0;
        UpdateMemory();
        ShowMemoryTooltip();
        RefreshResolution();
        RefreshFpsCeiling();
        previewDue = true;      // what earlier re-encodes really came to changes it too
    }

    if (open)
    {
        UpdateRecorderTab(dt);
        UpdateReencoderTab();
    }

    RefreshAutoCodecs(dt);      // after everything above that can change a size or rate, before it is sent below

    string state = Recording::State();
    if (dirty)
    {
        if (open && previewDue) ShowMemoryTooltip();        // (the bit rates count in it)
        sinceChange += dt;
        bool editing = fps.slider.dragging || bitrate.slider.dragging
            || buffer.slider.dragging || maxMb.slider.dragging || reFpsSlider.slider.dragging
            || minVmaf.slider.dragging || fps.input.focused || bitrate.input.focused || buffer.input.focused
            || maxMb.input.focused || EditingSections();
        if (sinceChange >= kApplyDelay && !editing)
        {
            dirty = false;
            Save();
            SendKeepSizes();
            if (state != "off") Start();
        }
    }
    bool toggled = false;
    for (uint i = 0; i < bottomRows.length(); i++)
        if (bottomRows[i].toggle.Clicked()) toggled = true;
    if (toggled)
    {
        bool enabling = !RecorderEnabled;
        if (enabling) Save();
        // Settings::Set persists it (and is how it survives a restart); if this plugin's own setting couldn't be
        // found (recorderEnabledIndex < 0: see FindOwnSettings), the variable is still assigned directly so the
        // button keeps working this session instead of silently doing nothing.
        if (recorderEnabledIndex >= 0) Settings::Set(recorderEnabledIndex, enabling ? "true" : "false");
        else RecorderEnabled = enabling;
        Log::Info(enabling ? "Recorder: enabled" + (Race::OnTrack() ? "" : " (will start once you're in a map)")
                            : "Recorder: disabled");
        // Starts or stops the recording thread from the new RecorderEnabled value: immediately, on a map; only once
        // one is entered, from the main menu (never drops an attempt already under way; see SyncRecorderState).
        SyncRecorderState();
        state = Recording::State();
    }
    controls.visible = open;
    if (open)
    {
        const string problem = Recording::Problem();
        for (uint i = 0; i < bottomRows.length(); i++)
        {
            bottomRows[i].Show();
            bottomRows[i].ShowProblem(problem);
        }
    }
    if (open && shownView == historyView) UpdateHistory(dt);
    if (open && shownView == againView) UpdateAgainForm();
    if (open && shownView == debugView) UpdateDebugTab(dt);
    UI::SetCursorVisible(open);
}

// "Single folder mode" was switched: new files follow it at once, the existing ones only if the player says so.
void AskToMove()
{
    singleFolderSeen = SingleFolderMode;
    askedToMove = false;
    if (Recording::FilesToMove(folder, SingleFolderMode) == 0) return;
    askedToMove = SingleFolderMode
        ? Settings::Ask("move existing files?", "New files are now saved directly in the output folder. Your existing recordings and re-encodes "
                        "there can be moved out of their map folders too. Map folders that end up empty are removed.", "move files", "leave them")
        : Settings::Ask("move existing files?", "New files are now saved in a folder for each map. Your existing recordings and re-encodes in the "
                        "output folder can be moved into their map folders too.", "move files", "leave them");
}

void TakeMoveAnswer()
{
    if (!askedToMove) return;
    const int answer = Settings::Answer();
    if (answer == 0) return;
    askedToMove = false;
    if (answer > 0) Recording::MoveFiles(folder, SingleFolderMode);
}

// A [Setting] changed (the player edited it on this plugin's native settings page, or Settings::Set did): re-resolve
// the folder if it changed, and mark the recorder's settings dirty so the next attempt picks up the rest.
void OnSettingsChanged()
{
    if (outputFolderIndex >= 0 && OutputFolder == "")
        Settings::Set(outputFolderIndex, kDefaultOutputFolder);
    string resolved = Recording::ResolveFolder(OutputFolder);
    folder = resolved != "" ? resolved : Recording::DefaultFolder();
    if (memoryInfo !is null) ShowMemoryTooltip();
    Recording::SetIntro(MapIntro);
    Recording::SetSingleFolder(SingleFolderMode);
    if (SingleFolderMode != singleFolderSeen) AskToMove();
    // Tells the re-encodes already queued or running what to do during runs, with the recorder off too. The first
    // Update() does it at launch.
    if (!firstUpdate) Recording::ResumeReencodes(DuringGameplay());
    Changed();
}

void OnDisabled()
{
    Recording::Disable();
    UI::SetCursorVisible(false);
}
