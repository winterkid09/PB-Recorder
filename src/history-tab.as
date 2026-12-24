// The History tab.
// Every source recording, newest first, each a card with the re-encodes made from it. The host keeps the list
// (Recording::History...) across game starts; the cards are built again only when it says something changed, and the
// progress of a re-encode is written into its card as it goes.
const uint kHistoryRows = 15;           // rows of text on a page, so the window never outgrows the screen
const uint kHistoryReencodes = 3;       // the last re-encodes shown of one recording
const float kHistoryTextWidth = 480;    // a problem's text wraps at it, so it doesn't make the window wider
const float kHistoryPreviewWidth = 160, kHistoryPreviewHeight = 90;     // the title card, left of a card's rows
const float kHistorySlideSeconds = 0.2;     // each of about 30 frames shown there while the mouse is over it
const float kHistoryLabelWidth = 80;    // "Source:" and "Re-enc:", so what follows them lines up
const uint kHistoryTitleLength = 48;    // characters of a map's name shown
const float kHistoryIcon = 24, kHistoryTrash = 28;    // (as tall as the buttons beside it)
const int kDoShowFolder = 0, kDoSaveSource = 1, kDoAgain = 2, kDoRetry = 4, kDoOlder = 5, kDoNewer = 6;
const int kDoAskDelete = 7, kDoDeleteSource = 8, kDoDeleteReencode = 9, kDoKeep = 10, kDoSwitch = 11, kDoCancel = 12;

class HistoryButton
{
    UI::Button@ button;
    int action;
    uint id;
}
class HistoryProgress
{
    UI::Text@ text;
    uint id;
}
class HistoryPicture
{
    int card;
    uint id;
}
array<HistoryButton@> historyButtons;
array<HistoryProgress@> historyProgress;    // the re-encodes on the page that are not done
array<HistoryPicture@> historyPictures;     // the cards on the page whose slideshow isn't there yet
array<uint> historyStarts = {0};            // where each page up to this one starts in the list
uint historyNext = 0;                       // where the next one would
uint historyVersion = 0;
int historyBottom = -1;                     // its row in bottomRows, the last there
float sinceProgress = 0;
uint historyDelete = 0;                     // the source or re-encode whose deletion is being asked about
string historyError;                        // why the last thing asked for could not be done

// The host's result for a recording, as HistorySource gives it.
class Source
{
    uint id = 0;
    string map, recorded, path, state, codec, error;
    double seconds = 0, megabytes = 0;
    int width = 0, height = 0, fps = 0, audioKbps = 0;

    bool Read(uint source)
    {
        id = source;
        return Recording::HistorySource(source, map, seconds, recorded, path, state, megabytes, width, height, fps, audioKbps,
                                        codec, error);
    }

    // It can be re-encoded (again).
    bool Available()
    {
        return state == "disk" || state == "memory";
    }

    string Title()
    {
        return Shortened(map, kHistoryTitleLength) + " (" + RunTime(seconds) + ")";
    }

    string Details()
    {
        int at = kEncoderKeys.find(codec);
        return VideoText(height, fps, at >= 0 ? kEncoderNames[at] : codec);
    }
}

// "1080p, 60 fps, (GPU) H.265": the picture's height, and the codec without its other name.
string VideoText(int height, int fps, string codec)
{
    int other = codec.findFirst(" (");
    if (other > 0) codec = codec.substr(0, other);
    return "" + height + "p, " + fps + " fps, " + codec;
}

// A race time: "00:27.184", or "1:02:03.004" from an hour up.
string RunTime(double seconds)
{
    int ms = int(Math::floor(seconds * 1000.0 + 0.5));
    int h = ms / 3600000, m = ms / 60000 % 60, s = ms / 1000 % 60;
    string rest = TwoDigits(s) + "." + (ms % 1000 < 100 ? "0" : "") + TwoDigits(ms % 1000);
    return h > 0 ? "" + h + ":" + TwoDigits(m) + ":" + rest : TwoDigits(m) + ":" + rest;
}

// "December 23rd, 2026 @ 5:17AM", from the host's "2026-12-23 05:17".
string DateText(const string &in recorded)
{
    const array<string> months = {"January", "February", "March", "April", "May", "June", "July", "August", "September", "October",
                                  "November", "December"};
    if (recorded.length() != 16) return recorded;
    const int month = int(parseInt(recorded.substr(5, 2))), day = int(parseInt(recorded.substr(8, 2)));
    const int hour = int(parseInt(recorded.substr(11, 2)));
    if (month < 1 || month > 12) return recorded;
    const bool teen = day >= 11 && day <= 13;
    const string ending = teen ? "th" : day % 10 == 1 ? "st" : day % 10 == 2 ? "nd" : day % 10 == 3 ? "rd" : "th";
    return months[month - 1] + " " + day + ending + ", " + recorded.substr(0, 4) + " @ " + (hour % 12 == 0 ? 12 : hour % 12)
        + recorded.substr(13, 3) + (hour < 12 ? "AM" : "PM");
}

string Size(double megabytes)
{
    return megabytes >= 1024 ? Megabytes(megabytes / 1024.0) + " GB" : Megabytes(megabytes) + " MB";
}

// The first `most` characters of `text` (UTF-8), with dots when there are more.
string Shortened(const string &in text, uint most)
{
    uint count = 0;
    for (uint i = 0; i < text.length(); i++)
    {
        if ((text[i] & 0xC0) == 0x80) continue;         // inside a character
        if (count++ == most) return text.substr(0, i) + "...";
    }
    return text;
}

// What there is to say of a source that is not simply on disk. Nothing when it was removed: its row is struck through.
string SourceStateText(const string &in state)
{
    if (state == "saving") return "Being saved to disk";
    if (state == "memory") return "Only in memory";
    if (state == "lost") return "Never saved";
    return "";
}

void ColorHistory(UI::Text@ text, const string &in state)
{
    if (state == "disk" || state == "finished") text.SetColor(0.434f, 0.839f, 0.0f, 1.0f);
    else if (state == "removed") text.SetColor(0.6f, 0.6f, 0.6f, 1.0f);
    else if (state == "lost" || state == "failed") text.SetColor(1.0f, 0.45f, 0.4f, 1.0f);
    else text.SetColor(1.0f, 0.85f, 0.2f, 1.0f);
}

string ReencodeStateText(uint id, const string &in state)
{
    if (state == "queued") return "Queued";
    if (state == "paused") return "Paused until the run ends";
    if (state == "finished") return "Finished";
    if (state == "failed") return "Failed";
    uint running = 0;
    int percent = 0, part = 0, parts = 0, attempt = 0;
    if (!Recording::ReencodeProgress(running, percent, part, parts, attempt) || running != id) return "In progress";
    return "In progress " + percent + "%";
}

string ReencodeSettingsText(uint id)
{
    string key;
    bool hardware = false;
    int w = 0, h = 0, rate = 0, audio = 0, most = 0, vmaf = 0;
    if (!Recording::HistorySettings(id, key, hardware, w, h, rate, audio, most, vmaf)) return "";
    int at = kReencoderKeys.find(key + (hardware ? "-hw" : "-sw"));
    return VideoText(h, rate, at >= 0 ? kReencoderNames[at] : key);
}

void AddHistoryButton(const string &in label, int action, uint id)
{
    HistoryButton entry;
    @entry.button = controls.AddButton(label);
    entry.button.size = 13;
    entry.action = action;
    entry.id = id;
    historyButtons.insertLast(entry);
}

void AddProblem(const string &in problem)
{
    UI::Text@ text = controls.AddText(problem, 13);
    text.SetWidth(kHistoryTextWidth);
    text.SetWrap(true);
    text.SetColor(1.0f, 0.45f, 0.4f, 1.0f);
    controls.NewRow();
}

// Green under 1 GB, orange under 10 GB, red from there on.
void ColorSize(UI::Text@ text, double megabytes)
{
    if (megabytes < 1024) text.SetColor(0.434f, 0.839f, 0.0f, 1.0f);
    else if (megabytes < 10240) text.SetColor(1.0f, 0.4f, 0.02f, 1.0f);
    else text.SetColor(1.0f, 0.1f, 0.08f, 1.0f);
}

// A row's name, what the file is and its size, then the state when there is one to tell; the row's buttons follow. Once the
// file is gone, or when it was never saved, what it was is struck through and has no size.
UI::Text@ AddHistoryRow(const string &in name, const string &in details, double megabytes, int files, const string &in state,
                        const string &in status)
{
    const bool gone = state == "removed" || state == "lost", sized = megabytes > 0 && !gone;
    UI::Text@ label = controls.AddText(name, 14);
    label.SetWidth(kHistoryLabelWidth);
    ColorHistory(label, state);
    controls.AddText(details + (sized ? "," : ""), 13).SetStrikethrough(gone);
    if (sized)
    {
        UI::Text@ size = controls.AddText(Size(megabytes) + (files > 1 ? " in " + files + " files" : ""), 13);
        size.SetGapBefore(5);
        ColorSize(size, megabytes);
    }
    controls.AddSpace(0);
    if (status.length() == 0) return null;
    UI::Text@ text = controls.AddText(status, 13);
    ColorHistory(text, state);
    return text;
}

// Whether a re-encode is still to be made, so its source can't be deleted.
bool StillNeeded(const array<uint>@ reencodes)
{
    for (uint i = 0; i < reencodes.length(); i++)
    {
        string status, path, problem;
        int files = 0;
        double megabytes = 0;
        if (Recording::HistoryReencode(reencodes[i], status, path, files, megabytes, problem) && status != "finished"
            && status != "failed") return true;
    }
    return false;
}

void AddDeleteButton(uint id, const string &in what, bool needed)
{
    HistoryButton entry;
    @entry.button = controls.AddIconButton("trash");
    entry.button.SetSize(kHistoryTrash, kHistoryTrash);
    entry.button.SetIconFill(true);
    entry.button.SetIconInset(5);
    entry.button.SetTooltip(needed ? "A re-encode still needs this " + what : "Delete this " + what);
    entry.button.enabled = !needed;
    entry.action = kDoAskDelete;
    entry.id = id;
    historyButtons.insertLast(entry);
}

// The question a trash can asks before its file goes for good. `action` is what the answer "Delete" does.
void AddDeleteQuestion(uint id, const string &in what, int action, bool last)
{
    if (historyDelete != id) return;
    UI::Text@ text = controls.AddText("Delete this " + what + " for good?" + (last ? " It is the last file of this run." : ""), 14);
    ColorHistory(text, "lost");
    controls.AddSpace(0);
    AddHistoryButton("Delete", action, id);
    AddHistoryButton("Keep", kDoKeep, id);
    controls.NewRow();
}

// How many of a recording and its re-encodes have a file on disk.
uint WithFiles(Source@ source, const array<uint>@ reencodes)
{
    uint count = source.state == "disk" ? 1 : 0;
    for (uint i = 0; i < reencodes.length(); i++)
    {
        string status, path, problem;
        int files = 0;
        double megabytes = 0;
        if (Recording::HistoryReencode(reencodes[i], status, path, files, megabytes, problem) && path.length() > 0) count++;
    }
    return count;
}

// Whether a re-encode other than this one has its turn.
bool AnotherRuns(uint id)
{
    uint running = 0;
    int percent = 0, part = 0, parts = 0, attempt = 0;
    return Recording::ReencodeProgress(running, percent, part, parts, attempt) && running != id;
}

// The re-encodes a card shows: every one with a file or still to be made, and of the others only as many of the latest as
// make it kHistoryReencodes.
array<uint> ShownReencodes(const array<uint>@ reencodes)
{
    array<bool> show(reencodes.length(), false);
    uint count = 0;
    for (uint i = 0; i < reencodes.length(); i++)
    {
        string status, path, problem;
        int files = 0;
        double megabytes = 0;
        if (!Recording::HistoryReencode(reencodes[i], status, path, files, megabytes, problem)) continue;
        show[i] = path.length() > 0 || status != "finished" && status != "failed";
        if (show[i]) count++;
    }
    for (uint i = reencodes.length(); i > 0 && count < kHistoryReencodes; i--)
    {
        if (show[i - 1]) continue;
        show[i - 1] = true;
        count++;
    }
    array<uint> shown;
    for (uint i = 0; i < reencodes.length(); i++)
        if (show[i]) shown.insertLast(reencodes[i]);
    return shown;
}

// Gives the cards on the page the slideshows that are there by now. The host makes them in the background.
void AddSlideshows()
{
    for (uint i = historyPictures.length(); i > 0; i--)
    {
        array<string>@ slides = Recording::HistorySlides(historyPictures[i - 1].id);
        if (slides.length() == 0) continue;
        controls.SetCardSlideshow(historyPictures[i - 1].card, slides, kHistorySlideSeconds);
        historyPictures.removeAt(i - 1);
    }
}

// The icon a run gets: a top 10 place has one of its own, where the place is known (not for runs recorded before it was kept).
string WithPlace(const string &in achievement, int rank)
{
    return achievement == "top10" && rank >= 2 && rank <= 10 ? achievement + "-" + rank : achievement;
}

// One recording and its re-encodes, beside its title card. "Show in folder" is on the recording's own row, "New re-encode"
// on the first row under it, and a trash can at the end of every row with a file.
void AddHistoryCard(Source@ source, const array<uint>@ reencodes)
{
    HistoryPicture picture;
    picture.card = controls.StartCard();
    picture.id = source.id;
    historyPictures.insertLast(picture);
    controls.SetCardPicture(picture.card, Recording::HistoryPreview(source.id), kHistoryPreviewWidth, kHistoryPreviewHeight);
    controls.AddText(Shortened(source.map, kHistoryTitleLength), 17);
    controls.AddText("|", 17).SetGapBefore(8);
    controls.AddText(DateText(source.recorded), 14).SetGapBefore(8);
    controls.AddSpace(0);
    controls.AddText(RunTime(source.seconds), 15);
    const string achievement = Recording::HistoryAchievement(source.id);
    if (kKeepKeys.find(achievement) >= 0) AddAchievementIcon(WithPlace(achievement, Recording::HistoryRank(source.id)), kHistoryIcon);
    controls.NewRow();
    const uint withFiles = WithFiles(source, reencodes);
    const string sourceName = "source recording", reencodeName = "re-encode";
    AddHistoryRow("Source:", source.Details(), source.megabytes, 1, source.state, SourceStateText(source.state));
    if (source.state == "memory") AddHistoryButton("Save source to disk", kDoSaveSource, source.id);
    if (withFiles > 0) AddHistoryButton("Show in folder", kDoShowFolder, source.id);
    if (source.state == "disk") AddDeleteButton(source.id, sourceName, StillNeeded(reencodes));
    controls.NewRow();
    if (source.state == "disk") AddDeleteQuestion(source.id, sourceName, kDoDeleteSource, withFiles == 1);
    if (source.error.length() > 0) AddProblem(source.error);
    bool again = source.Available();        // "New re-encode" is still to be placed
    const array<uint> shown = ShownReencodes(reencodes);
    for (uint i = 0; i < shown.length(); i++)
    {
        string status, path, problem;
        int files = 0;
        double megabytes = 0;
        if (!Recording::HistoryReencode(shown[i], status, path, files, megabytes, problem)) continue;
        const bool there = path.length() > 0;
        UI::Text@ text = AddHistoryRow("Re-enc:", ReencodeSettingsText(shown[i]), there ? megabytes : 0, files,
                                       status == "finished" && !there ? "removed" : status,
                                       status == "finished" ? "" : ReencodeStateText(shown[i], status));
        if (status != "finished" && status != "failed")
        {
            HistoryProgress entry;
            @entry.text = text;
            entry.id = shown[i];
            historyProgress.insertLast(entry);
        }
        if (status == "queued")
        {
            if (AnotherRuns(shown[i])) AddHistoryButton("Switch to this", kDoSwitch, shown[i]);
            AddHistoryButton("Cancel", kDoCancel, shown[i]);
        }
        if (status == "failed" && source.Available()) AddHistoryButton("Try again", kDoRetry, shown[i]);
        if (again) AddHistoryButton("New re-encode", kDoAgain, source.id);
        again = false;
        if (there) AddDeleteButton(shown[i], reencodeName, false);
        controls.NewRow();
        if (there) AddDeleteQuestion(shown[i], reencodeName, kDoDeleteReencode, withFiles == 1);
        if (problem.length() > 0 && problem != source.error) AddProblem(problem);
    }
    if (again)
    {
        UI::Text@ label = controls.AddText("Re-enc:", 14);
        label.SetWidth(kHistoryLabelWidth);
        label.SetColor(0.6f, 0.6f, 0.6f, 1.0f);
        controls.AddText("None yet", 13).SetColor(0.6f, 0.6f, 0.6f, 1.0f);
        controls.AddSpace(0);
        AddHistoryButton("New re-encode", kDoAgain, source.id);
        controls.NewRow();
    }
    controls.EndCard();
}

// The rows a recording's card takes on the page: three at least, for its picture. A problem's text is counted as two: it can
// be long.
uint HistoryRows(Source@ source, const array<uint>@ reencodes)
{
    uint rows = 2 + (source.error.length() > 0 ? 2 : 0) + (historyDelete == source.id ? 1 : 0);
    const array<uint> shown = ShownReencodes(reencodes);
    for (uint i = 0; i < shown.length(); i++)
    {
        string status, path, problem;
        int files = 0;
        double megabytes = 0;
        Recording::HistoryReencode(shown[i], status, path, files, megabytes, problem);
        rows += problem.length() > 0 && problem != source.error ? 3 : 1;
        if (historyDelete == shown[i]) rows++;
    }
    return rows < 3 ? 3 : rows;
}

void BuildHistory()
{
    const uint version = Recording::HistoryVersion();
    historyVersion = 0;             // until it is all there: a build cut short by the time limit is done again
    sinceProgress = 0;
    historyButtons.resize(0);
    historyProgress.resize(0);
    historyPictures.resize(0);
    controls.ClearView(historyView);
    array<uint>@ sources = Recording::HistorySources();
    while (historyStarts.length() > 1 && historyStarts[historyStarts.length() - 1] >= sources.length()) historyStarts.removeLast();
    uint start = historyStarts[historyStarts.length() - 1];
    historyNext = start;
    uint rows = 0;
    if (historyError.length() > 0) AddProblem(historyError);
    while (historyNext < sources.length())
    {
        Source source;
        if (source.Read(sources[historyNext]))
        {
            array<uint>@ reencodes = Recording::HistoryReencodes(source.id);
            rows += HistoryRows(source, reencodes);
            if (rows > kHistoryRows && historyNext > start) break;
            AddHistoryCard(source, reencodes);
        }
        historyNext++;
    }
    if (sources.length() == 0)
    {
        controls.AddText("Nothing recorded yet. Every saved run and its re-encodes are listed here.", 15);
        controls.NewRow();
    }
    if (historyStarts.length() > 1 || historyNext < sources.length())
    {
        if (historyStarts.length() > 1) AddHistoryButton("Newer", kDoNewer, 0);
        controls.AddSpace(0);
        controls.AddText("" + (start + 1) + " to " + historyNext + " of " + sources.length(), 13);
        controls.AddSpace(0);
        if (historyNext < sources.length()) AddHistoryButton("Older", kDoOlder, 0);
        controls.NewRow();
    }
    if (historyBottom >= 0) bottomRows.removeAt(historyBottom);      // (cleared with the rest of the view)
    historyBottom = int(bottomRows.length());
    bottomRows.insertLast(BottomRow());
    ColorTab(bottomRows[historyBottom].history, true);
    AddSlideshows();
    historyVersion = version;
}

void UpdateHistory(float dt)
{
    int action = -1;
    uint id = 0;
    for (uint i = 0; i < historyButtons.length(); i++)
    {
        if (!historyButtons[i].button.Clicked()) continue;
        action = historyButtons[i].action;
        id = historyButtons[i].id;
        // Until the list says how it went, a second click must not ask again.
        if (action == kDoSaveSource || action == kDoRetry || action == kDoDeleteSource || action == kDoDeleteReencode
            || action == kDoSwitch || action == kDoCancel) historyButtons[i].button.enabled = false;
    }
    if (action >= 0)
    {
        historyError = "";
        historyDelete = action == kDoAskDelete && historyDelete != id ? id : 0;     // any other click takes the question away
    }
    if (action == kDoShowFolder) Recording::ShowHistoryFolder(id);
    else if (action == kDoSaveSource) Recording::SaveSource(id);
    else if (action == kDoRetry) Recording::RetryReencode(id, historyError);
    else if (action == kDoDeleteSource) Recording::DeleteSource(id, historyError);
    else if (action == kDoSwitch) Recording::SwitchToReencode(id, historyError);
    else if (action == kDoCancel) Recording::CancelReencode(id, historyError);
    else if (action == kDoDeleteReencode) Recording::DeleteReencode(id, historyError);
    else if (action == kDoOlder) historyStarts.insertLast(historyNext);
    else if (action == kDoNewer) historyStarts.removeLast();
    else if (action == kDoAgain && OpenAgainForm(id)) return;
    if (action >= 0 || Recording::HistoryVersion() != historyVersion)
    {
        BuildHistory();
        return;
    }
    sinceProgress += dt;
    if (sinceProgress < 0.5f) return;
    sinceProgress = 0;
    AddSlideshows();
    for (uint i = 0; i < historyProgress.length(); i++)
    {
        string status, path, problem;
        int files = 0;
        double megabytes = 0;
        if (!Recording::HistoryReencode(historyProgress[i].id, status, path, files, megabytes, problem)) continue;
        string now = ReencodeStateText(historyProgress[i].id, status);
        if (now != historyProgress[i].text.text) historyProgress[i].text.text = now;
    }
}

// What the form's button does: while another re-encode is under way (or paused for a run) the new one waits behind it.
string AgainStartText(bool waits)
{
    return waits ? "Add to queue" : "Start re-encode";
}

// "New re-encode": the Re-encoder tab's choices for one recording that is still there. It starts from that tab's own
// (held under what the recording is) and changes none of them.
Source@ again;
UI::Text@ againTitle;
UI::Dropdown@ againRes;
UI::Dropdown@ againAudio;
array<int> againAudioListed;        // the bitrates in it
UI::Dropdown@ againCodec;
ChoiceSlider againFps, againVmaf;
Field againMb;
UI::Text@ againPreview;
UI::Button@ againStart;
UI::Button@ againCancel;
array<int> againW, againH;
string againShown;
string againStartShown;

void BuildAgainForm()
{
    @againTitle = controls.AddText("", 16);
    controls.NewRow();
    RowStart("Resolution", "Never larger than the recording.");
    @againRes = controls.AddDropdown(kControlWidth);
    StyleDropdown(againRes);
    controls.NewRow();
    RowStart("Frame rate", "The recording's frame rate divided by a whole number, " + kMinReFps + " or more. In H.265 a re-encode is held to "
             + kMaxH265ReFps + " fps.");
    againFps.Create(controls, "fps");
    controls.NewRow();
    RowStart("Audio bitrate", "Never more than the recording's.");
    @againAudio = controls.AddDropdown(kControlWidth);
    StyleDropdown(againAudio);
    controls.NewRow();
    RowStart("Output codec", ReCodecTooltip(false));
    @againCodec = controls.AddDropdown(kControlWidth);
    StyleDropdown(againCodec);
    for (uint i = 0; i < kReencoderNames.length(); i++) againCodec.AddOption(kReencoderNames[i]);
    controls.NewRow();
    RowStart("Quality Range", "The lowest quality (VMAF) the re-encode may drop to so it fits the size.");
    againVmaf.Create(controls, "- " + kMaxVmaf, "Range: ", 135);
    againVmaf.SetValues(VmafChoices(), kDefaultMinVmaf);
    controls.NewRow();
    RowStart("Max file size", "The recording is split into parts when needed to fit the size limit.");
    againMb.Create(controls, 1, kMaxFileMb, 1000, 1, 50, "MB");
    controls.NewRow();
    @againPreview = controls.AddText("", 15);
    controls.NewRow();
    controls.AddSpace(0);
    @againCancel = controls.AddButton("Back");
    againStartShown = AgainStartText(false);
    @againStart = controls.AddButton(againStartShown);
    controls.AddSpace(0);
}

bool OpenAgainForm(uint id)
{
    Source source;
    if (!source.Read(id) || !source.Available())
    {
        historyError = "That source recording is no longer available.";
        return false;
    }
    @again = source;
    againTitle.text = "New re-encode of " + source.Title();
    array<string> names;
    ReResOptions(source.width, source.height, source.width, source.height, againW, againH, names);
    againRes.ClearOptions();
    for (uint i = 0; i < names.length(); i++) againRes.AddOption(names[i]);
    againRes.selected = ReResPick(againW, againH, reWidth, reHeight);
    ListAudio(againAudio, AudioChoices(source.audioKbps), againAudioListed);
    againAudio.selected = AudioPick(againAudioListed, reAudio);
    againCodec.selected = reencoder;
    againFps.SetValues(ReFpsOptions(source.fps, ReCodec()), reFps);
    againVmaf.Set(minVmaf.Value());
    againMb.Set(maxMb.value);
    againShown = "";
    ShowTab(againView);
    return true;
}

void UpdateAgainForm()
{
    if (againCancel.Clicked())
    {
        ShowHistory();
        return;
    }
    againFps.Poll();
    againVmaf.Poll();
    againMb.Poll();
    string key = kReencoderKeys[Clamp(againCodec.selected, 0, int(kReencoderKeys.length()) - 1)];
    if (againCodec.Changed()) againFps.SetValues(ReFpsOptions(again.fps, CodecOfKey(key)), againFps.Value());
    int at = Clamp(againRes.selected, 0, int(againW.length()) - 1);
    int audio = againAudioListed[Clamp(againAudio.selected, 0, int(againAudioListed.length()) - 1)];
    int vmaf = 0, files = 0;
    double mb = 0;
    bool ok = Recording::PlanReencode(again.width, again.height, again.fps, again.audioKbps, againW[at], againH[at],
                                      againFps.Value(), audio, kCodecKeys[CodecOfKey(key)], HardwareOfKey(key), againMb.value,
                                      againVmaf.Value(), (again.seconds > 1 ? again.seconds : 1.0), vmaf, files, mb,
                                      kAudioCodecKeys[audioCodec]);
    string text = ok ? "Prediction: " + files + (files == 1 ? " file" : " files") + " | " + Megabytes(mb) + "MB each | VMAF " + vmaf
                     : "Prediction: these settings are not valid.";
    if (text != againShown)
    {
        againShown = text;
        againPreview.text = text;
    }
    const string start = AgainStartText(AnotherRuns(0));        // it can start or finish while the form is open
    if (start != againStartShown)
    {
        againStartShown = start;
        againStart.label = start;
    }
    if (!againStart.Clicked()) return;
    Recording::Reencode(again.id, kCodecKeys[CodecOfKey(key)], HardwareOfKey(key), againW[at], againH[at], againFps.Value(), audio,
                        againMb.value, againVmaf.Value(), DuringGameplay(), historyError, kAudioCodecKeys[audioCodec]);
    ShowHistory();
}

void ShowHistory()
{
    historyDelete = 0;
    ShowTab(historyView);
    BuildHistory();
}
