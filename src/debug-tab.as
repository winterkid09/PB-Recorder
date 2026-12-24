// The Debug tab: what the recorder is doing, the last error, the versions and the log.
UI::Text@ debugState;
UI::Text@ debugFolder;
UI::Text@ debugError;
UI::Text@ debugVersions;
UI::Button@ openLog;
UI::Dropdown@ logFilter;
UI::TextArea@ logArea;
uint shownLogLines = 0;
float sinceDebug = 0;
const uint kLogLinesShown = 300;
const float kDebugValueWidth = 440;

// A name and the text it returns.
UI::Text@ AddStatus(const string &in name)
{
    controls.AddText(name, 14).SetWidth(kRowLabelWidth);
    UI::Text@ value = controls.AddText("", 13);
    value.SetWidth(kDebugValueWidth);
    value.SetWrap(true);
    controls.NewRow();
    return value;
}

void BuildDebugTab()
{
    controls.AddLine();         // under the tab buttons
    controls.NewRow();
    @debugState = AddStatus("Recorder");
    @debugFolder = AddStatus("Output folder");
    @debugError = AddStatus("Last error");
    @debugVersions = AddStatus("Versions");
    debugVersions.text = "Plugin manager " + Host::Version() + ", PB Recorder " + Plugins::InstalledVersion("pb-recorder");
    controls.AddText("Log", 14).SetWidth(kRowLabelWidth);
    @logFilter = controls.AddDropdown(kControlWidth);
    logFilter.SetGapBefore(kRowGap);
    StyleDropdown(logFilter);
    logFilter.AddOption("Recorder");
    logFilter.AddOption("And all problems");
    logFilter.AddOption("Everything");
    logFilter.selected = 0;
    @openLog = controls.AddButton("Open host.log");
    openLog.size = 13;
    controls.NewRow();
    @logArea = controls.AddTextArea(kRowLabelWidth + kRowGap + kDebugValueWidth, 280, 11);
    controls.NewRow();
    bottomRows.insertLast(BottomRow());
}

string StateText(const string &in state)
{
    if (state == "off") return "Off";
    if (state == "starting") return "Starting";
    if (state == "armed") return "Enabled, waiting for the next attempt";
    if (state == "recording") return "Recording this attempt";
    if (state == "error") return "Stopped by an error";
    return state;
}

// Lines from this plugin and the recording code; with filter 1 every warning and error too; 2 is all.
bool ShowsLine(const string &in line, int filter)
{
    if (filter == 2) return true;
    if (line.findFirst("] [pb-recorder] ") >= 0 || line.findFirst("] [recorder] ") >= 0
        || line.findFirst("] [recording] ") >= 0 || line.findFirst("recording:") >= 0)
        return true;
    return filter == 1 && (line.findFirst("] [warn] [") >= 0 || line.findFirst("] [error] [") >= 0);
}

void ShowLog()
{
    const uint count = Log::LineCount();
    array<string> lines;
    for (uint i = count; i > 0 && lines.length() < kLogLinesShown; i--)
    {
        const string line = Log::Line(i - 1);
        if (line == "") break;          // older lines are no longer kept
        if (ShowsLine(line, logFilter.selected)) lines.insertLast(line);
    }
    string text;
    for (uint n = lines.length(); n > 0; n--) text += lines[n - 1] + (n > 1 ? "\n" : "");
    logArea.text = text == "" ? "Nothing logged yet." : text;
    shownLogLines = count;
}

void ShowDebug()
{
    ShowTab(debugView);
    sinceDebug = 1;
}

void UpdateDebugTab(float dt)
{
    if (openLog.Clicked()) Log::OpenFile();
    const bool filtered = logFilter.Changed();
    sinceDebug += dt;
    if (sinceDebug < 0.5f && !filtered) return;
    sinceDebug = 0;
    debugState.text = StateText(Recording::State()) + (dirty ? " (settings change pending)" : "");
    debugFolder.text = folder;
    const string err = Recording::Error();
    debugError.text = err != "" ? err : "None";
    if (filtered || Log::LineCount() != shownLogLines) ShowLog();
}
