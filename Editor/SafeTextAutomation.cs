using System.Reflection;
using System.Windows;
using System.Windows.Automation.Peers;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// The editor's crashes of 2026-12-22 (b902): WPF's accessibility code (UI Automation) killed the program with
/// Environment.FailFast ("Unrecoverable system error") in TextRangeAdaptor..ctor, from TextRangeProviderWrapper.Clone. A
/// program on the PC reading text boxes through UI Automation (the touch keyboard, voice typing, a text cursor indicator,
/// a grammar checker...) held a piece of a text box's text while the editor replaced that text - moving between the
/// Object, Container and Sprite editors - and WPF's own check failed. A FailFast can't be caught by anything, so the cure
/// is to never hand out those pieces: every text box keeps its automation (its value is still read out), but without the
/// Text pattern - the one that gives out text ranges.
/// </summary>
internal static class SafeTextAutomation
{
    private static FieldInfo? _peerField;
    private static PropertyInfo? _hasPeer;
    private static bool _ready;

    public static bool Installed => _ready;

    public static void Install()
    {
        try
        {
            _peerField = typeof(UIElement).GetField("AutomationPeerField", BindingFlags.NonPublic | BindingFlags.Static);
            _hasPeer = typeof(UIElement).GetProperty("HasAutomationPeer", BindingFlags.NonPublic | BindingFlags.Instance);
            _ready = _peerField is not null && _hasPeer is not null;
        }
        catch { _ready = false; }
        if (!_ready) return;
        EventManager.RegisterClassHandler(typeof(TextBoxBase), FrameworkElement.LoadedEvent, new RoutedEventHandler((s, _) => Fix(s as TextBoxBase)), true);
        // Made earlier than Loaded (or again): put right whenever a box is focused or its text changes - before any reader is handed a piece.
        EventManager.RegisterClassHandler(typeof(TextBoxBase), UIElement.GotKeyboardFocusEvent, new System.Windows.Input.KeyboardFocusChangedEventHandler((s, _) => Fix(s as TextBoxBase)), true);
        EventManager.RegisterClassHandler(typeof(TextBoxBase), TextBoxBase.TextChangedEvent, new TextChangedEventHandler((s, _) => Fix(s as TextBoxBase)), true);
    }

    /// <summary>The text box's automation peer: ours, without the Text pattern (set before anyone asks for one).</summary>
    public static void Fix(TextBoxBase? box)
    {
        if (!_ready || box is null) return;
        try
        {
            var field0 = _peerField!.GetValue(null)!;
            if ((bool)_hasPeer!.GetValue(box)! && field0.GetType().GetMethod("GetValue")!.Invoke(field0, new object[] { box }) is SafeTextBoxPeer or SafeRichTextBoxPeer) return; // ours already
            AutomationPeer? peer = box switch
            {
                TextBox t => new SafeTextBoxPeer(t),
                RichTextBox r => new SafeRichTextBoxPeer(r),
                _ => null
            };
            if (peer is null) return;
            var field = _peerField!.GetValue(null)!;
            field.GetType().GetMethod("SetValue")!.Invoke(field, new object[] { box, peer });
            _hasPeer.SetValue(box, true);
        }
        catch { }
    }

    private sealed class SafeTextBoxPeer : TextBoxAutomationPeer
    {
        public SafeTextBoxPeer(TextBox owner) : base(owner) { }
        public override object? GetPattern(PatternInterface patternInterface) => patternInterface == PatternInterface.Text ? null : base.GetPattern(patternInterface);
    }

    private sealed class SafeRichTextBoxPeer : RichTextBoxAutomationPeer
    {
        public SafeRichTextBoxPeer(RichTextBox owner) : base(owner) { }
        public override object? GetPattern(PatternInterface patternInterface) => patternInterface == PatternInterface.Text ? null : base.GetPattern(patternInterface);
    }
}
