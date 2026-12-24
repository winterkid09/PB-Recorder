// The Re-encoder tab: what a re-encode is made with, what Auto picks, and the size prediction.

// Auto's frame rate: the highest of the choices up to 120 (the lowest when they are all above it).
int AutoReFps(const array<int> &in choices)
{
    int best = choices[0];
    for (uint i = 0; i < choices.length(); i++)
        if (choices[i] <= kAutoReFpsCeiling) best = choices[i];
    return best;
}

// The frame rates a re-encode may use in codec index `codec` (see CodecOfKey): the above, but in H.265 none over 300
// (when the recording's own rate has none to offer at or under it, the list is left as it is).
array<int> ReFpsOptions(int recordingFps, int codec)
{
    array<int> choices = FpsChoices(recordingFps);
    if (codec != 1 || choices[0] > kMaxH265ReFps) return choices;
    array<int> held;
    for (uint i = 0; i < choices.length(); i++)
        if (choices[i] <= kMaxH265ReFps) held.insertLast(choices[i]);
    return held;
}

int ReCodec()
{
    return CodecOfKey(kReencoderKeys[reencoder]);
}

string ReFpsTooltip()
{
    array<int> choices = ReFpsOptions(fps.value, ReCodec());
    string list;
    for (uint i = choices.length(); i > 0; i--)
    {
        if (list.length() > 0) list += i == 1 ? " and " : ", ";
        list += "" + choices[i - 1];
    }
    return "The recording's frame rate divided by a whole number, " + kMinReFps + " or more: a " + fps.value
        + " fps recording offers " + list + ". Auto uses the highest up to " + kAutoReFpsCeiling + ", or less (down to 60) for a run too long to fit one file. In H.265 a re-encode is held to "
        + kMaxH265ReFps + " fps.";
}

// The frame rate slider follows the recording's and the codec's: Auto's choice, or the largest choice at or under the
// one picked (so a rate is only ever lowered to fit, never raised).
void FillReFps()
{
    array<int> choices = ReFpsOptions(fps.value, ReCodec());
    reFpsSlider.SetValues(choices, autoReFps.on ? AutoReFps(choices) : reFps);
    reFps = reFpsSlider.Value();
    string tip = ReFpsTooltip();
    if (tip != reFpsText)
    {
        reFpsText = tip;
        reFpsInfo.SetTooltip(tip);
    }
}

// One line an option, "128kbps: standard", for the audio bitrates up to `most`.
string AudioTooltip(int most)
{
    string text;
    const array<int> choices = AudioChoices(most);
    for (uint i = 0; i < choices.length(); i++)
    {
        if (text.length() > 0) text += "\n";
        text += "" + choices[i] + "kbps: " + kAudioLabels[kAudioKbps.find(choices[i])];
    }
    return text;
}

// The audio bitrates up to `most` that the chosen codec makes, lowest first; its lowest when that is already more.
array<int> AudioChoices(int most)
{
    const bool aac = kAudioCodecKeys[audioCodec] == "aac";
    array<int> choices;
    for (uint i = 0; i < kAudioKbps.length(); i++)
    {
        if (aac && (kAudioKbps[i] < kMinAacKbps || kAudioKbps[i] > kMaxAacKbps)) continue;
        if (choices.length() == 0 || kAudioKbps[i] <= most) choices.insertLast(kAudioKbps[i]);
    }
    return choices;
}

// The highest of `choices` that is at most `kbps`, or else their lowest.
int AudioPick(const array<int> &in choices, int kbps)
{
    int at = 0;
    for (uint i = 1; i < choices.length(); i++)
        if (choices[i] <= kbps) at = int(i);
    return at;
}

// Makes a dropdown offer `choices`; `listed` is what it has now. (Only when that changes: see reResShown.)
void ListAudio(UI::Dropdown@ box, const array<int> &in choices, array<int> &inout listed)
{
    if (choices == listed) return;
    box.ClearOptions();
    for (uint i = 0; i < choices.length(); i++) box.AddOption("" + choices[i] + " kb/s");
    listed = choices;
}

// The recording's audio bitrates, which depend on the codec: one it doesn't make becomes the nearest it does.
void FillAudio()
{
    ListAudio(audioBox, AudioChoices(kAudioKbps[kAudioKbps.length() - 1]), audioListed);
    const int at = AudioPick(audioListed, audioKbps);
    audioKbps = audioListed[at];
    audioBox.selected = at;
    audioInfo.SetTooltip(AudioTooltip(audioListed[audioListed.length() - 1]) + "\n\n" + kAudioCodecTip);
}

// The audio bitrates up to the recording's (a re-encode never has more than the recording). Auto is the recording's own.
void FillReAudio()
{
    ListAudio(reAudioBox, AudioChoices(audioKbps), reAudioListed);
    const int at = AudioPick(reAudioListed, autoReAudio.on ? audioKbps : reAudio);
    reAudio = reAudioListed[at];
    reAudioBox.selected = at;
    string tip = AudioTooltip(audioKbps);
    if (tip != reAudioText)
    {
        reAudioText = tip;
        reAudioInfo.SetTooltip(tip);
    }
}

// The sizes a re-encode may be: the Recorder tab's list (the game's own size `baseW`x`baseH` and the tiers under it) cut to
// what the recording (`recW`x`recH`) is, since a re-encode is never larger. Largest first.
void ReResOptions(int baseW, int baseH, int recW, int recH, array<int> &out ws, array<int> &out hs, array<string> &out names)
{
    array<int> allW, allH;
    array<string> allNames;
    GeneratePresets(baseW, baseH, allW, allH, allNames);
    ws.resize(0);
    hs.resize(0);
    names.resize(0);
    for (uint i = 0; i < allW.length(); i++)
    {
        if (allW[i] > recW || allH[i] > recH) continue;
        ws.insertLast(allW[i]);
        hs.insertLast(allH[i]);
        names.insertLast(allNames[i]);
    }
    if (ws.length() == 0)       // the recording's size is not one of the game's tiers: it is the only choice
    {
        ws.insertLast(recW);
        hs.insertLast(recH);
        names.insertLast("" + recH + "p (" + recW + "x" + recH + ")");
    }
}

// Which of the listed sizes a re-encode is at: the wanted one if it is listed, else the nearest one under its height
// (the smallest when none is under it, the largest when nothing was wanted yet).
int ReResPick(const array<int> &in ws, const array<int> &in hs, int wantW, int wantH)
{
    for (uint i = 0; i < ws.length(); i++)
        if (ws[i] == wantW && hs[i] == wantH) return int(i);
    if (wantH <= 0) return 0;
    for (uint i = 0; i < hs.length(); i++)
        if (hs[i] <= wantH) return int(i);
    return int(ws.length()) - 1;
}

// The size list follows the recording. Auto is the recording's own size.
void FillReRes()
{
    array<string> names;
    ReResOptions(gameW > 0 ? gameW : (width > 0 ? width : 1920), gameH > 0 ? gameH : (height > 0 ? height : 1080),
                 width, height, reResW, reResH, names);
    string listed;
    for (uint i = 0; i < names.length(); i++) listed += names[i] + "|";
    if (listed != reResShown)       // (only when the list changes: it is built again with the whole window otherwise)
    {
        reResBox.ClearOptions();
        for (uint i = 0; i < names.length(); i++) reResBox.AddOption(names[i]);
        reResShown = listed;
    }
    int at = ReResPick(reResW, reResH, autoReRes.on ? width : reWidth, autoReRes.on ? height : reHeight);
    reWidth = reResW[at];
    reHeight = reResH[at];
    reResBox.selected = at;
    string tip = "Never larger than the recording. Auto uses the recording's size (" + width + "x" + height + "), or less (down to 720p) for a run too long to fit one file.";
    if (tip != reResText)
    {
        reResText = tip;
        reResInfo.SetTooltip(tip);
    }
}

bool ReencoderWorks(const string &in key, int w, int h, int rate)
{
    if (!HardwareOfKey(key)) return rate <= kMaxCpuAv1Fps;
    return Recording::HardwareEncoderSupported(w, h, rate, kCodecKeys[CodecOfKey(key)]);
}

// Auto's codec: the first of kAutoReencoderKeys that works at the re-encode's picture and rate.
// True when it picked another codec.
bool RefreshReCodec()
{
    if (!autoReCodec.on) return false;
    int at = kReencoderKeys.find("h264-hw");
    for (uint i = 0; i < kAutoReencoderKeys.length(); i++)
    {
        if (ReencoderWorks(kAutoReencoderKeys[i], reWidth, reHeight, reFps))
        {
            at = kReencoderKeys.find(kAutoReencoderKeys[i]);
            break;
        }
    }
    if (at == reencoder) return false;
    reencoder = at;
    reencoderBox.selected = at;
    FillReFps();            // H.265 holds the frame rate to 300
    return true;
}

// The list of codecs and what each is like, for its (i).
string ReCodecTooltip(bool withAuto = true)
{
    string text;
    for (uint i = 0; i < kReencoderNames.length(); i++)
        text += kReencoderNames[i] + " - " + kReencoderTips[i] + "\n";
    return !withAuto ? text.substr(0, text.length() - 1) : text + "Auto uses (CPU) AV1. Above " + kMaxCpuAv1Fps + " fps it uses the first graphics card encoder that works: AV1, then H.265, then H.264.";
}

// A re-encode is never larger or faster than the recording: when the recording's size or rate changes, the lists
// follow it (Auto choices move with it, the others are held under it).
void FollowRecording()
{
    if (width == followW && height == followH && fps.value == followFps) return;
    followW = width;
    followH = height;
    followFps = fps.value;
    FillReRes();
    FillReFps();
}

string TwoDigits(int n)
{
    return (n < 10 ? "0" : "") + n;
}

// Megabytes to the hundredth: "12.34".
string Megabytes(double mb)
{
    int hundredths = int(Math::floor(mb * 100.0 + 0.5));
    return "" + (hundredths / 100) + "." + TwoDigits(hundredths % 100);
}

// A run length as "01:06" (minutes:seconds), or "1:01:06" from an hour up.
string Clock(int seconds)
{
    int h = seconds / 3600, m = (seconds % 3600) / 60, s = seconds % 60;
    return h > 0 ? "" + h + ":" + TwoDigits(m) + ":" + TwoDigits(s) : TwoDigits(m) + ":" + TwoDigits(s);
}

// The run length at a place on the slider (per mille): 1 second to 3 hours on a log scale.
int SecondsAt(int perMille)
{
    return int(Math::floor(kPreviewShortest * Math::pow(kPreviewSpan, double(perMille) / 1000.0) + 0.5));
}

// A place on the slider as saved up to 0.4.0, when it started at 10 seconds (10 * 1080 ^ position), moved to the same run
// length on today's slider: log(10) / log(10800) along, then the old slider's log(1080) / log(10800) of the way.
int PreviewPositionFromOld(int perMille)
{
    return int(Math::floor(247.928 + 0.752072 * double(perMille) + 0.5));
}

// The saved place on the slider, or a minute's.
int LoadPreviewPosition()
{
    int old = LoadInt("run_pos", -1);
    int fallback = old >= 0 ? PreviewPositionFromOld(Clamp(old, 0, 1000)) : kPreviewDefault;
    return Clamp(LoadInt("run_position", fallback), 0, 1000);
}

int PreviewPosition()
{
    return int(Math::floor(double(previewSlider.value) * 1000.0 + 0.5));
}

// What the re-encoder would do with a run of the slider's length under the current settings, in two lines:
// "Prediction: A PB of 01:00 outputs: 1 file | 12.34MB each | 1080p60.", and in its (i) the VMAF it reaches. The sums are for the
// whole recording, kPreviewExtraSeconds longer than the run shown. The host does them
// (Recording::PlanReencode), a few operations, so this runs as the slider moves and never encodes anything. Red when
// the size limit is too small for it.
void ShowPreview()
{
    previewDue = false;
    previewAt = PreviewPosition();
    int seconds = SecondsAt(PreviewPosition());
    string reKey = kReencoderKeys[reencoder];
    int vmaf = 0, files = 0;
    double mb = 0;
    int w = reWidth, h = reHeight, rate = reFps;
    int fitW = 0, fitH = 0, fitFps = 0;
    if ((autoReRes.on || autoReFps.on)
        && Recording::FitReencode(reWidth, reHeight, reFps, reAudio, kCodecKeys[CodecOfKey(reKey)], HardwareOfKey(reKey), maxMb.value,
                                  minVmaf.Value(), double(seconds) + kPreviewExtraSeconds, autoReRes.on, autoReFps.on,
                                  fitW, fitH, fitFps, kAudioCodecKeys[audioCodec]))
    {
        w = fitW;
        h = fitH;
        rate = fitFps;
    }
    bool ok = Recording::PlanReencode(width, height, fps.value, audioKbps, w, h,
                                      rate, reAudio, kCodecKeys[CodecOfKey(reKey)], HardwareOfKey(reKey), maxMb.value,
                                      minVmaf.Value(), double(seconds) + kPreviewExtraSeconds, vmaf, files, mb,
                                      kAudioCodecKeys[audioCodec]);
    string text = ok ? "Prediction: A PB of " + Clock(seconds) + " outputs:\n" + files + (files == 1 ? " file" : " files") + " | "
                         + Megabytes(mb) + "MB each | " + h + "p" + rate + "."
                     : "Prediction: these settings are not valid.";
    string tip = "VMAF = " + (ok ? "" + vmaf : "-") + "\nIncludes 5 seconds for the countdown and results.";
    int band = !ok || mb > double(maxMb.value) ? 1 : 0;
    string shown = text + "|" + tip + "|" + band;
    if (shown == previewShown) return;
    previewShown = shown;
    previewResult.text = text;
    previewInfo.SetTooltip(tip);
    if (band != previewBand)
    {
        previewBand = band;
        if (band == 1) previewResult.SetColor(1.0f, 0.45f, 0.4f, 1.0f);
        else previewResult.SetColor(1.0f, 1.0f, 1.0f, 1.0f);
    }
}

// The Quality target slider: red for 60 to 69, yellow for 70 to 89, green for 90 and up.
void ColorQuality()
{
    int band = minVmaf.Value() >= 90 ? 2 : (minVmaf.Value() >= 70 ? 1 : 0);
    if (band == qualityBand) return;
    qualityBand = band;
    if (band == 0) minVmaf.slider.SetColor(1.0f, 0.25f, 0.25f, 1.0f);
    else if (band == 1) minVmaf.slider.SetColor(1.0f, 0.85f, 0.2f, 1.0f);
    else minVmaf.slider.SetColor(0.434f, 0.839f, 0.0f, 1.0f);
}

void BuildReencoderTab()
{
    controls.AddLine();         // under the tab buttons, above the Auto column's heading
    controls.NewRow();
    @reResInfo = RowStart("Resolution", "");
    @reResBox = controls.AddDropdown(kControlWidth);
    StyleDropdown(reResBox);
    autoReRes.Create();
    controls.NewRow();
    @reFpsInfo = RowStart("Frame rate", "");
    reFpsSlider.Create(controls, "fps");
    autoReFps.Create();
    controls.NewRow();
    @reAudioInfo = RowStart("Audio bitrate", "");
    @reAudioBox = controls.AddDropdown(kControlWidth);
    StyleDropdown(reAudioBox);
    autoReAudio.Create();
    controls.NewRow();
    @reCodecInfo = RowStart("Output codec", ReCodecTooltip());
    @reencoderBox = controls.AddDropdown(kControlWidth);
    StyleDropdown(reencoderBox);
    for (uint i = 0; i < kReencoderNames.length(); i++) reencoderBox.AddOption(kReencoderNames[i]);
    reencoderBox.selected = reencoder;
    autoReCodec.Create();
    controls.NewRow();
    @reQualityInfo = RowStart("Quality Range", "Set the quality range based on the VMAF scale. (Video Multimethod Assessment Fusion)"
            "\nYou set the minimum; the maximum is always 95. The slider's colour tells how noticeable the compression will be.");
    minVmaf.Create(controls, "- " + kMaxVmaf, "Range: ", 135);       // the top of the range is fixed
    minVmaf.SetValues(VmafChoices(), autoReQuality.on ? kDefaultMinVmaf : LoadInt("minvmaf", kDefaultMinVmaf));
    ColorQuality();
    autoReQuality.Create();
    controls.NewRow();
    RowStart("Max file size", "The re-encoder estimates quality and splits the recording into parts when needed to fit the size limit.");
    maxMb.Create(controls, 1, kMaxFileMb, 1000, 1, LoadInt("maxmb", 50), "MB");
    controls.NewRow();
    controls.AddLine();         // above this: the settings; between the lines: what they come to
    controls.NewRow();
    controls.AddSpace(0);
    @previewResult = controls.AddText("", 16);
    previewResult.SetWidth(kPreviewWidth);
    previewResult.SetWrap(true);
    previewResult.SetAlign(1);
    @previewInfo = AddInfo("");
    controls.AddSpace(0);
    controls.NewRow();
    @previewSlider = controls.AddSlider(0);
    previewSlider.value = float(LoadPreviewPosition()) / 1000.0f;
    savedPreview = PreviewPosition();
    controls.NewRow();
    bottomRows.insertLast(BottomRow());
}

void UpdateReencoderTab()
{
    if (maxMb.Poll()) Changed();
    // The recording's size and rate come first: they bound everything here. Not while the frame rate is being dragged or
    // typed: the lists it fills are only needed once it settles (and filling a dropdown builds the window again, which makes
    // a slider held down jump to 0).
    if (!fps.slider.dragging && !fps.input.focused) FollowRecording();

    int did = autoReRes.Read(reResBox.Changed() && reResBox.selected >= 0 && reResBox.selected < int(reResW.length()));
    if (did == kPicked)
    {
        reWidth = reResW[reResBox.selected];
        reHeight = reResH[reResBox.selected];
    }
    else if (did == kAutoClicked) FillReRes();
    if (did != kNothing) Changed();

    did = autoReFps.Read(reFpsSlider.Poll());
    if (did == kPicked) reFps = reFpsSlider.Value();
    else if (did == kAutoClicked) FillReFps();
    if (did != kNothing) Changed();

    did = autoReAudio.Read(reAudioBox.Changed());
    if (did == kPicked) reAudio = reAudioListed[Clamp(reAudioBox.selected, 0, int(reAudioListed.length()) - 1)];
    else if (did == kAutoClicked) FillReAudio();
    if (did != kNothing) Changed();

    did = autoReCodec.Read(reencoderBox.Changed());
    if (did == kPicked)
    {
        reencoder = Clamp(reencoderBox.selected, 0, int(kReencoderKeys.length()) - 1);
        FillReFps();        // H.265 holds the frame rate to 300
    }
    else if (did == kAutoClicked) RefreshReCodec();
    if (did != kNothing) Changed();

    if (autoReQuality.Read(minVmaf.Poll()) != kNothing) Changed();
    if (autoReQuality.on && minVmaf.Value() != kDefaultMinVmaf)
    {
        minVmaf.Set(kDefaultMinVmaf);
        Changed();
    }
    ColorQuality();

    if (shownView != reencodeView) return;
    if (previewDue || PreviewPosition() != previewAt) ShowPreview();
    if (!previewSlider.dragging && PreviewPosition() != savedPreview)
    {
        savedPreview = PreviewPosition();
        Storage::Set("run_position", "" + savedPreview);
    }
}
