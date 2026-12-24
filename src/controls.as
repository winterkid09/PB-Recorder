// The building blocks of the window: number fields, sliders, the Auto boxes and how a setting row is laid out.

int Clamp(int v, int lo, int hi)
{
    return v < lo ? lo : (v > hi ? hi : v);
}

bool IsNumber(const string &in s)
{
    if (s.length() == 0 || s.length() > 9) return false;
    for (uint i = 0; i < s.length(); i++)
        if (s[i] < 48 || s[i] > 57) return false;
    return true;
}

int LoadInt(const string &in key, int fallback)
{
    string s = Storage::Get(key, "");
    return IsNumber(s) ? int(parseInt(s)) : fallback;
}

// A whole number setting: a box to type it into, its unit, and a slider (arrow keys work too), together as wide as a
// dropdown.
class Field
{
    UI::Slider@ slider;
    UI::TextInput@ input;
    int lo = 0, hi = 0, sliderHi = 0, step = 1;
    int value = 0;
    bool tenths = false;
    bool wasFocused = false;
    string shown = "";

    void Create(UI::Window@ window, int low, int high, int sliderHigh, int stepBy, int start, const string &in unit)
    {
        lo = low;
        hi = high;
        step = stepBy;
        sliderHi = sliderHigh < lo + step ? lo + step : sliderHigh;
        value = Fit(start);
        @input = window.AddTextInput(kEntryWidth, "", 16);
        input.clearOnSubmit = false;        // Enter keeps the number on screen
        input.value = "" + value;
        shown = "" + value;
        UI::Text@ unitText = window.AddText(unit, 14);
        unitText.SetWidth(kUnitWidth);
        unitText.SetGapBefore(kGap);
        @slider = window.AddSlider(kSliderWidth);
        slider.step = float(step) / float(sliderHi - lo);
        slider.value = Fraction();
    }

    float Fraction()
    {
        float f = float(value - lo) / float(sliderHi - lo);
        return f < 0 ? 0 : (f > 1 ? 1 : f);
    }

    int Fit(int v)
    {
        int n = int(Math::floor(double(v - lo) / double(step) + 0.5));
        return Clamp(lo + n * step, lo, hi);
    }

    // A new top of the range; the value stays inside it. The bounds always apply (so Poll() clamps correctly once
    // the player lets go), but never while the player is mid-drag or mid-typing: forcing value/slider.value then
    // fought the player's own input, snapping the slider back and forth between its old value and the cursor.
    void SetRange(int high)
    {
        hi = high;
        sliderHi = hi < lo + step ? lo + step : hi;
        slider.step = float(step) / float(sliderHi - lo);
        if (slider.dragging || input.focused) return;
        value = Fit(value);
        slider.value = Fraction();
        Show();
    }

    // For a value the script set (not the player); skipped for the same reason while the player is mid-drag or
    // mid-typing (an Auto setting following something external must never fight the player's own input).
    void Set(int v)
    {
        if (slider.dragging || input.focused) return;
        value = Fit(v);
        slider.value = Fraction();
        Show();
    }

    void Show()
    {
        string text = tenths ? ("" + (value / 10) + "." + (value % 10)) : ("" + value);
        if (!input.focused && text != shown)
        {
            input.value = text;
            shown = text;
        }
    }

    bool Commit(const string &in text)
    {
        bool valid = IsNumber(text);
        int parsed = valid ? int(parseInt(text)) : 0;
        if (tenths)
        {
            int dot = text.findFirst(".");
            valid = dot < 0 ? IsNumber(text) : dot > 0 && IsNumber(text.substr(0, dot))
                    && dot + 2 == int(text.length()) && IsNumber(text.substr(dot + 1));
            if (valid)
            {
                int whole = int(parseInt(dot < 0 ? text : text.substr(0, dot)));
                parsed = whole > hi / 10 ? hi : whole * 10 + (dot < 0 ? 0 : int(parseInt(text.substr(dot + 1))));
            }
        }
        if (!valid)
        {
            shown = "";             // put the number back
            Show();
            return false;
        }
        int v = Fit(parsed);
        shown = "";
        bool changed = v != value;
        value = v;
        slider.value = Fraction();
        Show();
        return changed;
    }

    // True when the player changed the value this frame.
    bool Poll()
    {
        bool changed = false;
        if (input.focused)
            wasFocused = true;
        else if (wasFocused)
        {
            wasFocused = false;
            changed = Commit(input.typed);
        }
        if (input.Submitted()) changed = Commit(input.text) || changed;
        float v = slider.value;
        float expected = Fraction();
        if (v - expected > 0.0001f || expected - v > 0.0001f)
        {
            int n = int(Math::floor(double(v) * double(sliderHi - lo) / double(step) + 0.5));
            value = Clamp(lo + n * step, lo, hi);
            changed = true;
        }
        Show();
        return changed;
    }

    void SetVisible(bool on)
    {
        slider.visible = on;
        input.visible = on;
    }

    void SetEnabled(bool on)
    {
        slider.enabled = on;
        input.enabled = on;
    }
}

// A slider over a short, ascending list of whole numbers: it snaps to them and the chosen one is shown beside it.
class ChoiceSlider
{
    UI::Slider@ slider;
    UI::Text@ label;
    array<int> values;
    string lead, suffix;       // shown around the value: "Range: " + 90 + " " + "- 95"
    int index = 0;
    string shown = "";

    // `unit` follows the value ("fps" -> "120 fps"), `before` leads it; the text is `labelWidth` wide and the slider
    // after it takes the rest of a dropdown's width.
    void Create(UI::Window@ window, const string &in unit, const string &in before = "", float labelWidth = 70)
    {
        suffix = unit;
        lead = before;
        @label = window.AddText("", 15);
        label.SetWidth(labelWidth);
        label.SetGapBefore(kGap);
        @slider = window.AddSlider(kControlWidth - labelWidth - kGap);
    }

    int Value()
    {
        return values.length() > 0 ? values[index] : 0;
    }

    float Fraction()
    {
        return values.length() > 1 ? float(index) / float(values.length() - 1) : 0.0f;
    }

    // A new list. The largest value at or under `wanted` stays chosen (the smallest when there is none).
    void SetValues(const array<int> &in list, int wanted)
    {
        values = list;
        int at = 0;
        for (uint i = 0; i < values.length(); i++)
            if (values[i] <= wanted) at = int(i);
        index = at;
        slider.step = values.length() > 1 ? 1.0f / float(values.length() - 1) : 1.0f;
        slider.enabled = values.length() > 1;
        if (!slider.dragging) slider.value = Fraction();
        Show();
    }

    // For a value the script set (not the player); skipped while the player is dragging.
    void Set(int wanted)
    {
        if (slider.dragging) return;
        for (uint i = 0; i < values.length(); i++)
            if (values[i] <= wanted) index = int(i);
        slider.value = Fraction();
        Show();
    }

    void Show()
    {
        string text = lead + Value() + " " + suffix;
        if (text != shown)
        {
            label.text = text;
            shown = text;
        }
    }

    // True when the player moved it to another value this frame.
    bool Poll()
    {
        if (values.length() < 2) return false;
        int n = Clamp(int(Math::floor(double(slider.value) * double(values.length() - 1) + 0.5)), 0, int(values.length()) - 1);
        bool changed = n != index;
        index = n;
        if (!slider.dragging)
        {
            float f = Fraction();
            if (slider.value - f > 0.0001f || f - slider.value > 0.0001f) slider.value = f;
        }
        Show();
        return changed;
    }
}

// A slider over a list of stops, each with a text of its own ("Never", "10s", "1GB"): it snaps to them and the chosen one
// is shown beside it (not with a `labelWidth` of 0). The stops need not be ascending, so a "Never" can stand at either end
// with a value like -1.
class StepSlider
{
    UI::Slider@ slider;
    UI::Text@ label;
    UI::Text@ longLabel;            // the same in smaller letters, for a text too long for the column
    array<int> values;
    array<string> labels;
    int index = 0;
    string shown = "";

    void Create(UI::Window@ window, const array<int> &in stops, const array<string> &in texts, int wanted,
                float labelWidth = 80, float sliderWidth = kSliderWidth)
    {
        values = stops;
        labels = texts;
        if (labelWidth > 0)
        {
            @label = window.AddText("", 15);
            label.SetWidth(labelWidth);
            label.SetGapBefore(kGap);
            @longLabel = window.AddText("", 10);
            longLabel.SetWidth(labelWidth);
            longLabel.SetGapBefore(kGap);
            longLabel.visible = false;
        }
        @slider = window.AddSlider(sliderWidth);
        slider.step = 1.0f / float(values.length() - 1);
        Set(wanted);
    }

    int Value()
    {
        return values[index];
    }

    float Fraction()
    {
        return float(index) / float(values.length() - 1);
    }

    // The stop nearest to `wanted`. The value always changes; the handle only while the player isn't holding it.
    void Set(int wanted)
    {
        double nearest = -1;
        for (uint i = 0; i < values.length(); i++)
        {
            double away = Math::abs(double(values[i]) - double(wanted));
            if (nearest >= 0 && away >= nearest) continue;
            nearest = away;
            index = int(i);
        }
        if (!slider.dragging) slider.value = Fraction();
        Show();
    }

    void Show()
    {
        if (label is null || labels[index] == shown) return;
        shown = labels[index];
        const bool isLong = shown.length() > 8;
        (isLong ? longLabel : label).text = shown;
        label.visible = !isLong;
        longLabel.visible = isLong;
    }

    // True when the player moved it to another stop this frame.
    bool Poll()
    {
        int last = int(values.length()) - 1;
        int n = Clamp(int(Math::floor(double(slider.value) * double(last) + 0.5)), 0, last);
        bool changed = n != index;
        index = n;
        if (!slider.dragging)
        {
            float f = Fraction();
            if (slider.value - f > 0.0001f || f - slider.value > 0.0001f) slider.value = f;
        }
        Show();
        return changed;
    }
}

// What reading a row found: nothing, a value the player picked by hand (Auto goes off), or a click on its Auto box.
const int kNothing = 0, kPicked = 1, kAutoClicked = 2;
array<AutoBox@> kAutoBoxes;         // all of them, to load and save

// A row's Auto box, right after its control: whether Auto is on, saved under `key`.
class AutoBox
{
    UI::CheckBox@ box;
    string key;
    bool on = true;

    AutoBox(const string &in storageKey)
    {
        key = storageKey;
        kAutoBoxes.insertLast(this);
    }

    void Load(const string &in fallback) { on = Storage::Get(key, fallback) != "0"; }
    void Save() { Storage::Set(key, on ? "1" : "0"); }

    void Create()
    {
        @box = controls.AddCheckBox("Auto", 15);
        box.checked = on;
    }

    void Set(bool value)
    {
        on = value;
        if (box !is null) box.checked = value;
    }

    // What the player did to the row this frame; `picked` is whether its control changed. A click on the box comes first:
    // a value committed on the same frame must not undo it.
    int Read(bool picked)
    {
        if (box.Changed())
        {
            on = box.checked;
            return kAutoClicked;
        }
        if (!picked) return kNothing;
        Set(false);
        return kPicked;
    }
}

// A small round (i) whose tooltip holds an explanation too long for the row.
UI::Image@ AddInfo(const string &in tip)
{
    UI::Image@ info = controls.AddImage("host:info.png", kInfoSize, kInfoSize);
    info.SetTooltip(tip);
    return info;
}

// Every setting row on the Recorder and Re-encoder tabs is laid out the same way: its (i) first, then its name, then its
// control (`kControlWidth` wide), then its Auto box. So the (i)s, the controls and the Auto boxes each make a column.
UI::Image@ RowStart(const string &in name, const string &in tip, float size = 14)
{
    controls.SetRowSize(kRowHeight, kRowSpace);
    UI::Image@ info = AddInfo(tip);
    controls.AddText(name, size).SetWidth(kRowLabelWidth);
    return info;
}

// The host's own picture of an achievement: one of kKeepKeys, or "top10-4" for one place in the top 10.
string AchievementPicture(const string &in achievement)
{
    return "host:achievement-" + achievement + ".png";
}

UI::Image@ AddAchievementIcon(const string &in achievement, float size)
{
    return controls.AddImage(AchievementPicture(achievement), size, size);
}

// The VMAF values the quality range's slider offers, lowest first.
array<int> VmafChoices()
{
    array<int> choices;
    for (int v = kMinVmaf; v <= kMaxVmaf; v++) choices.insertLast(v);
    return choices;
}

// A heading of the Recorder tab whose rows are shown and hidden by a click on it. Which are shown is remembered.
class Section
{
    string key;
    bool open = false;
    int heading = -1, rows = -1;
    UI::Image@ arrow;

    Section(const string &in storageKey) { key = storageKey; }

    // The heading; the rows added after it, up to EndFold, are the section's. `tip` is for an (i) in front ("": none).
    void Start(const string &in title, const string &in tip = "")
    {
        open = Storage::Get(key, "0") == "1";
        heading = controls.StartCard(true);
        controls.SetCardStyle(heading, 0, 0, 0, 0, 0, 2);
        if (tip != "") AddInfo(tip);
        controls.AddText(title, 15);
        @arrow = controls.AddImage(Arrow(), kArrowSize, kArrowSize);
        arrow.SetGapBefore(kRowGap);
        controls.AddSpace(0);           // the whole width takes the click
        controls.EndCard();
        rows = controls.StartFold(open);
    }

    string Arrow() { return open ? "host:fold-open.png" : "host:fold-closed.png"; }

    void Poll()
    {
        if (!controls.CardClicked(heading)) return;
        open = !open;
        Storage::Set(key, open ? "1" : "0");
        arrow.path = Arrow();
        controls.SetFoldOpen(rows, open);
    }
}

// The row under every tab: Debug and History on the left, the recorder's switch on the right. Debug is grey,
// yellow after a warning and red after an error.
class BottomRow
{
    UI::Button@ debug;
    UI::Button@ history;
    UI::Button@ toggle;
    UI::Image@ tick;
    UI::Text@ text;
    int shown = -1;                 // what the switch shows: 1 active, 0 inactive
    string problem;                 // what Debug shows: Recording::Problem()'s

    BottomRow()
    {
        controls.AddLine();
        controls.NewRow();
        @debug = controls.AddButton("Debug");
        debug.size = 13;
        @history = controls.AddButton("History");
        history.size = 13;
        controls.AddSpace(0);
        @tick = controls.AddImage("host:check.png", 26, 26);
        @text = controls.AddText("", 17);
        text.SetFont(kFont, "Regular");
        text.SetGapBefore(2);
        @toggle = controls.AddIconButton("host:toggle-off.png");
        toggle.SetSize(52, 28);
        toggle.SetIconFill(true);
        toggle.SetBackground(0, 0, 0, 0);
        toggle.SetGapBefore(kGap);
        Show();
    }

    void Show()
    {
        const int now = RecorderEnabled ? 1 : 0;
        if (now == shown) return;
        shown = now;
        tick.visible = RecorderEnabled;
        text.text = RecorderEnabled ? "Active" : "Inactive";
        toggle.icon = RecorderEnabled ? "host:toggle-on.png" : "host:toggle-off.png";
    }

    void ShowProblem(const string &in now)
    {
        if (now == problem) return;
        problem = now;
        // #2D2A1D and #EBCB56, or #321B20 and #F95467, on screen: the game draws a button at half its colour.
        if (problem == "warning")
        {
            debug.SetBackground(0.0529f, 0.0469f, 0.0248f, 1);
            debug.SetTextColor(0.8308f, 0.5972f, 0.0931f, 1);
        }
        else if (problem == "error")
        {
            debug.SetBackground(0.0644f, 0.0222f, 0.0291f, 1);
            debug.SetTextColor(0.9473f, 0.0887f, 0.1356f, 1);
        }
        else
        {
            debug.SetBackground(0.15f, 0.15f, 0.15f, 1);
            debug.SetTextColor(1, 1, 1, 1);
        }
    }
}
array<BottomRow@> bottomRows;       // one on each tab

void ColorTab(UI::Button@ tab, bool on)
{
    tab.SetTextColor(on ? 0.434f : 1, on ? 0.839f : 1, on ? 0 : 1, 1);
}

void ShowTab(int view)
{
    controls.ShowView(view);
    shownView = view;
    ColorTab(settingsTab, view == settingsView);
    ColorTab(reencodeTab, view == reencodeView);
    for (uint i = 0; i < bottomRows.length(); i++) ColorTab(bottomRows[i].history, view == historyView);
}

void StyleDropdown(UI::Dropdown@ d)
{
    d.SetStyle(DROP_R, DROP_G, DROP_B, 1, HOVER_R, HOVER_G, HOVER_B, 1, 1, 1, 0.5647f, 0.9047f, 0.0319f);
}
