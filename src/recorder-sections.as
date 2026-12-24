// The two sections of the Recorder tab that a click on their heading shows: which source recordings to discard, and when to stop
// recording a run. Each has a function that adds its rows, one that reads them and one that says whether a slider or box of it
// is being changed right now.
Section discardSection("show_discard"), stopSection("show_stop");

// Never, 10 to 90 MB, 100 to 900 MB, 1 to 9 GB, 10 to 90 GB, 100 to 900 GB, 1 TB and always.
array<int> KeepStops()
{
    array<int> stops = {kKeepNone};
    const array<int> units = {10, 100, 1024, 10240, 102400};
    for (uint u = 0; u < units.length(); u++)
        for (int n = 1; n <= 9; n++) stops.insertLast(n * units[u]);
    stops.insertLast(1048576);
    stops.insertLast(kKeepAll);
    return stops;
}

// When a source is discarded: over this size, whatever its size, or never.
string DiscardText(int mb)
{
    if (mb == kKeepNone) return "Always";
    if (mb == kKeepAll) return "Never";
    return "> " + (mb >= 1048576 ? "" + (mb / 1048576) + " TB" : mb >= 1024 ? "" + (mb / 1024) + " GB" : "" + mb + " MB");
}

// `from` with one size set to `mb`. More impressive runs are raised to it, and it stays at or over the less impressive ones:
// lowering one never makes the recordings of another go sooner.
array<int> WithKeepSize(const array<int> &in from, int at, int mb)
{
    array<int> sizes = from;
    if (at > 0 && mb < from[at - 1]) mb = from[at - 1];
    sizes[at] = mb;
    for (uint i = uint(at) + 1; i < sizes.length(); i++)
        if (sizes[i] < mb) sizes[i] = mb;
    return sizes;
}

// A profile from before these sizes had a single "Delete original file after re-encode": off kept every recording, so it
// still does. On becomes the defaults, which only ever keep more.
void LoadKeepSizes()
{
    for (uint i = 0; i < kKeepKeys.length(); i++)
        keepMb[i] = LoadInt("keep_" + kKeepKeys[i], DeleteOriginalAfterReencode ? kKeepDefaults[i] : kKeepAll);
    for (uint i = 1; i < keepMb.length(); i++)
        if (keepMb[i] < keepMb[i - 1]) keepMb[i] = keepMb[i - 1];
    SendKeepSizes();
}

void SendKeepSizes()
{
    Recording::KeepSources(keepMb[0], keepMb[1], keepMb[2], keepMb[3], keepMb[4], keepMb[5], keepMb[6]);
}

array<StepSlider> keepSliders(7);
array<UI::Text@> discardTexts;   // what each says, after it
int keepHeld = -1;              // the slider being dragged
array<int> keepBefore;          // the sizes when that began: the ones it raises go back as it does

// The columns are the tab's own: the (i), the names (after an icon), the controls.
const float kAchievementIcon = 26;
const float kSectionSliderWidth = 144;
const float kDiscardTextWidth = 100;

void BuildKeepSourceOptions()
{
    discardSection.Start("Discard source recording when",
            "After a recording's first successful re-encode, its source is deleted if it is bigger than this, by the best thing the "
            "run achieved: a World Record, a Top 10 place, a medal time, or a personal best without a medal (PB). Without a "
            "successful re-encode, nothing is deleted.\n"
            "A more impressive run is never deleted at a smaller size than a less impressive one, so raising a size can raise the "
            "ones below it.\nA run whose place could not be read from the leaderboard counts as WR.");
    const array<int> stops = KeepStops();
    array<string> texts;
    for (uint i = 0; i < stops.length(); i++) texts.insertLast(DiscardText(stops[i]));
    for (uint i = 0; i < kKeepKeys.length(); i++)
    {
        controls.AddSpace(kInfoSize);
        AddAchievementIcon(kKeepKeys[i], kAchievementIcon).SetGapBefore(kRowGap);
        UI::Text@ name = controls.AddText(kKeepNames[i], 14);
        name.SetGapBefore(kGap);
        name.SetWidth(kRowLabelWidth - kAchievementIcon - kGap);
        keepSliders[i].Create(controls, stops, texts, keepMb[i], 0, kSectionSliderWidth);
        UI::Text@ text = controls.AddText("", 15);
        text.SetGapBefore(kGap);
        text.SetWidth(kDiscardTextWidth);
        discardTexts.insertLast(text);
        controls.NewRow();
    }
    controls.EndFold();
    ShowDiscardTexts();
}

void ShowDiscardTexts()
{
    for (uint i = 0; i < discardTexts.length(); i++)
    {
        const string text = DiscardText(keepSliders[i].Value());
        if (discardTexts[i].text != text) discardTexts[i].text = text;
    }
}

void UpdateKeepSourceOptions()
{
    discardSection.Poll();
    for (uint i = 0; i < keepSliders.length(); i++)
    {
        const bool moved = keepSliders[i].Poll();
        const bool held = keepSliders[i].slider.dragging;
        if (held && keepHeld != int(i))
        {
            keepHeld = int(i);
            keepBefore = keepMb;
        }
        if (moved)
        {
            array<int> sizes = WithKeepSize(keepHeld == int(i) ? keepBefore : keepMb, int(i), keepSliders[i].Value());
            for (uint n = 0; n < sizes.length(); n++)
                if (keepSliders[n].Value() != sizes[n]) keepSliders[n].Set(sizes[n]);
            if (sizes != keepMb) Changed();
            keepMb = sizes;
            ShowDiscardTexts();
        }
        if (!held && keepHeld == int(i)) keepHeld = -1;
    }
}

// When the run being recorded is dropped before it ends: its recording is thrown away and the next run is recorded as
// usual. The host does the watching (Recording::SetStopRules).
const int kNever = -1;
// Auto is what the Output criteria needs.
const array<string> kTimeLimitKeys = {"auto", "never", "wr", "top10", "author", "gold", "silver", "bronze", "pb", "custom"};
const array<string> kTimeLimitNames = {"Auto", "Never", "WR", "Top 10", "Author", "Gold", "Silver", "Bronze", "PB", "Custom"};
const int kLongestTimeLimit = 86400000;     // milliseconds: a day
const float kStopReadoutWidth = 130;
const float kStopBoxWidth = 130;            // the dropdown
const float kStopValueWidth = 80;           // "10m", before a slider
StepSlider stopPaused, stopFreeCam, stopUnfocused;
UI::Dropdown@ stopTimeBox;
UI::TextInput@ stopTimeInput;               // the time in use; typing one makes it Custom
UI::CheckBox@ stopDeathBox;
string stopTimeKey = "auto";                // the choice, one of kTimeLimitKeys
int stopCustomMs = 60000;
bool stopTimeFocused = false;
string stopTimeShown = "";                  // the readout's text, as last set or taken
float sinceStopTime = 0;

// Instantly, every second up to a minute, every minute up to an hour, every hour up to a day, Never.
void StopDelays(array<int> &out seconds, array<string> &out texts)
{
    seconds = array<int> = {0};
    texts = array<string> = {"Instantly"};
    for (int n = 1; n < 60; n++) { seconds.insertLast(n); texts.insertLast("" + n + "s"); }
    for (int n = 1; n < 60; n++) { seconds.insertLast(n * 60); texts.insertLast("" + n + "m"); }
    for (int n = 1; n < 24; n++) { seconds.insertLast(n * 3600); texts.insertLast("" + n + "h"); }
    seconds.insertLast(86400);
    texts.insertLast("1d");
    seconds.insertLast(kNever);
    texts.insertLast("Never");
}

// A time as the player types it, in milliseconds: "83.5", "1:23.5" or "1:02:03.456". -1 when it isn't one.
int ParseTimeLimit(const string &in text)
{
    array<string>@ parts = text.split(":");
    if (parts.length() == 0 || parts.length() > 3) return -1;
    string last = parts[parts.length() - 1];
    int ms = 0;
    int dot = last.findFirst(".");
    if (dot >= 0)
    {
        string fraction = last.substr(dot + 1);
        if (!IsNumber(fraction) || fraction.length() > 3) return -1;
        while (fraction.length() < 3) fraction += "0";
        ms = int(parseInt(fraction));
        parts[parts.length() - 1] = last.substr(0, dot);
    }
    double seconds = 0;
    for (uint i = 0; i < parts.length(); i++)
    {
        if (!IsNumber(parts[i]) || (i > 0 && parseInt(parts[i]) > 59)) return -1;
        seconds = seconds * 60 + double(parseInt(parts[i]));
    }
    double total = seconds * 1000 + ms;
    return total > 0 && total <= kLongestTimeLimit ? int(total) : -1;
}

void ApplyStopRules()
{
    Recording::SetStopRules(stopPaused.Value(), stopFreeCam.Value(), stopTimeKey == "auto" ? "save" : stopTimeKey,
                            double(stopCustomMs) / 1000.0, stopDeathBox.checked, stopUnfocused.Value());
}

void SaveStopOptions()
{
    Storage::Set("stop_paused", "" + stopPaused.Value());
    Storage::Set("stop_freecam", "" + stopFreeCam.Value());
    Storage::Set("stop_unfocused", "" + stopUnfocused.Value());
    Storage::Set("stop_time", stopTimeKey);
    Storage::Set("auto_stop_time", stopTimeKey == "auto" ? "1" : "0");      // (a box of its own before: see LoadStopTime)
    Storage::Set("stop_time_custom_ms", "" + stopCustomMs);
    Storage::Set("stop_death", stopDeathBox.checked ? "1" : "0");
}

// A stored delay: whole seconds, or -1 for Never.
int LoadDelay(const string &in key, int fallback)
{
    return Storage::Get(key, "") == "-1" ? kNever : LoadInt(key, fallback);
}

// The start of a row: its name, as far in as the heading beside an (i).
void StopRow(const string &in name)
{
    controls.AddSpace(kInfoSize);
    controls.AddText(name, 14).SetWidth(kRowLabelWidth);
}

// Auto was a box beside the dropdown, and before that a choice called "Match Output Criteria" ("save").
void LoadStopTime()
{
    stopTimeKey = Storage::Get("stop_time", "auto");
    if (Storage::Get("auto_stop_time", "") == "1" || stopTimeKey == "save") stopTimeKey = "auto";
    if (kTimeLimitKeys.find(stopTimeKey) < 0) stopTimeKey = "auto";
    stopCustomMs = Clamp(LoadInt("stop_time_custom_ms", 60000), 1, kLongestTimeLimit);
}

void BuildStopOptions()
{
    array<int> seconds;
    array<string> texts;
    StopDelays(seconds, texts);
    stopSection.Start("Discard the recording early when");
    // The run's recording is dropped once the pause menu was open, the free camera (inspect mode) on or another program in
    // front this long in one go.
    StopRow("Paused for");
    stopPaused.Create(controls, seconds, texts, LoadDelay("stop_paused", 10), kStopValueWidth, kSectionSliderWidth);
    controls.NewRow();
    StopRow("In free-cam for");
    stopFreeCam.Create(controls, seconds, texts, LoadDelay("stop_freecam", 600), kStopValueWidth, kSectionSliderWidth);
    controls.NewRow();
    StopRow("Not focused for");
    stopUnfocused.Create(controls, seconds, texts, LoadDelay("stop_unfocused", 60), kStopValueWidth, kSectionSliderWidth);
    controls.NewRow();
    StopRow("The ball dies");
    @stopDeathBox = controls.AddCheckBox("", 15);
    stopDeathBox.checked = Storage::Get("stop_death", "0") == "1";
    controls.NewRow();
    LoadStopTime();
    // A second past this time, so that a close finish is never lost; no limit on a map that doesn't have the time.
    StopRow("The timer passes");
    @stopTimeBox = controls.AddDropdown(kStopBoxWidth);
    StyleDropdown(stopTimeBox);
    for (uint i = 0; i < kTimeLimitNames.length(); i++) stopTimeBox.AddOption(kTimeLimitNames[i]);
    @stopTimeInput = controls.AddTextInput(kStopReadoutWidth, "", 16);
    stopTimeInput.clearOnSubmit = false;
    ShowStopTime();
    controls.NewRow();
    controls.EndFold();
    ApplyStopRules();
}

// The time after which the run on this map is dropped now, as the readout shows it.
string StopTimeText(const string &in choice, double limit)
{
    return limit > 0 ? RunTime(limit) : choice == "never" ? "Never" : "--:--.---";
}

// Shows the choice and its time, but never over what the player is typing.
void ShowStopTime()
{
    const int at = kTimeLimitKeys.find(stopTimeKey);
    if (stopTimeBox.selected != at) stopTimeBox.selected = at;
    const double limit = stopTimeKey == "custom" ? double(stopCustomMs) / 1000.0
                                                 : Recording::StopTimeLimit(stopTimeKey == "auto" ? "save" : stopTimeKey, saveKey);
    const string time = StopTimeText(stopTimeKey, limit);
    if (stopTimeInput.focused || time == stopTimeShown) return;
    stopTimeInput.value = time;
    stopTimeShown = time;
}

// A time typed into the readout is the Custom time from then on. One that can't be read is put back to what it was.
bool CommitStopTime(const string &in text)
{
    const int ms = ParseTimeLimit(text);
    stopTimeShown = "";         // written again, the way times are shown
    if (ms < 0) return false;
    stopCustomMs = ms;
    stopTimeKey = "custom";
    return true;
}

void UpdateStopOptions(float dt)
{
    stopSection.Poll();
    bool changed = stopPaused.Poll();
    changed = stopFreeCam.Poll() || changed;
    changed = stopUnfocused.Poll() || changed;
    changed = stopDeathBox.Changed() || changed;
    bool timeChanged = stopTimeBox.Changed();
    if (timeChanged) stopTimeKey = kTimeLimitKeys[Clamp(stopTimeBox.selected, 0, int(kTimeLimitKeys.length()) - 1)];
    // Leaving the box takes what was typed, as Enter does, but only looking at it changes nothing.
    if (stopTimeInput.Submitted()) timeChanged = CommitStopTime(stopTimeInput.text) || timeChanged;
    else if (stopTimeFocused && !stopTimeInput.focused && stopTimeInput.typed != stopTimeShown)
        timeChanged = CommitStopTime(stopTimeInput.typed) || timeChanged;
    stopTimeFocused = stopTimeInput.focused;
    sinceStopTime += dt;
    if (timeChanged || stopTimeShown == "" || sinceStopTime >= 0.5f)
    {
        sinceStopTime = 0;
        ShowStopTime();
    }
    if (!changed && !timeChanged) return;
    ApplyStopRules();
    Changed();
}

bool EditingSections()
{
    return keepHeld >= 0 || stopPaused.slider.dragging || stopFreeCam.slider.dragging || stopUnfocused.slider.dragging
        || stopTimeInput.focused;
}
