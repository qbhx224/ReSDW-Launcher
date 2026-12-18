using Android.App;
using Android.Graphics;
using Android.Views;
using Android.Widget;
using ReSDW.Launcher.Localization;

namespace ReSDW.Launcher.Game;

/// <summary>
/// Full-screen native loading overlay shown while SMAPI initializes mods asynchronously.
/// Automatically removes itself when SMAPI reports ready=true.
/// </summary>
public sealed class StartupOverlay
{
    private readonly Activity _activity;
    private FrameLayout? _overlay;
    private TextView? _statusText;
    private TextView? _detailText;
    private bool _dismissed;

    public StartupOverlay(Activity activity)
    {
        _activity = activity;
    }

    public void Attach()
    {
        if (_dismissed) return;
        _activity.RunOnUiThread(() =>
        {
            if (_dismissed || _activity.IsDestroyed || _activity.IsFinishing) return;
            var root = _activity.FindViewById<FrameLayout>(Android.Resource.Id.Content);
            if (root == null) return;

            if (_overlay == null)
            {
                _overlay = new FrameLayout(_activity);
                _overlay.SetBackgroundColor(Color.ParseColor("#0F1218"));

                var box = new LinearLayout(_activity)
                {
                    Orientation = Orientation.Vertical
                };
                box.SetGravity(GravityFlags.Center);
                box.SetPadding(48, 48, 48, 48);

                string smapiVer = Core.SmapiCoreManager.GetInstalledSmapiVersion();
                var title = new TextView(_activity)
                {
                    Text = string.IsNullOrEmpty(smapiVer) ? "ReSDW · SMAPI" : $"ReSDW · SMAPI {smapiVer}",
                    TextSize = 20f
                };
                title.SetTextColor(Color.ParseColor("#F0B443"));
                title.Gravity = GravityFlags.Center;

                var spinner = new ProgressBar(_activity) { Indeterminate = true };

                _statusText = new TextView(_activity)
                {
                    Text = HostStrings.Get("launch.starting"),
                    TextSize = 14f
                };
                _statusText.SetTextColor(Color.ParseColor("#F3F5F9"));
                _statusText.Gravity = GravityFlags.Center;
                _statusText.SetPadding(0, 24, 0, 8);

                _detailText = new TextView(_activity)
                {
                    Text = HostStrings.Get("launch.isolated"),
                    TextSize = 11f
                };
                _detailText.SetTextColor(Color.ParseColor("#8B95A8"));
                _detailText.Gravity = GravityFlags.Center;

                box.AddView(title);
                box.AddView(spinner);
                box.AddView(_statusText);
                box.AddView(_detailText);

                _overlay.AddView(box, new FrameLayout.LayoutParams(
                    ViewGroup.LayoutParams.MatchParent,
                    ViewGroup.LayoutParams.MatchParent));
            }

            if (_overlay.Parent is ViewGroup vg && vg != root)
                vg.RemoveView(_overlay);
            if (_overlay.Parent == null)
                root.AddView(_overlay, new FrameLayout.LayoutParams(
                    ViewGroup.LayoutParams.MatchParent,
                    ViewGroup.LayoutParams.MatchParent));
            _overlay.BringToFront();
        });
    }

    public void Report(string message, int severity, bool ready)
    {
        _activity.RunOnUiThread(() =>
        {
            if (_activity.IsDestroyed) return;
            if (ready)
            {
                Dismiss();
                return;
            }
            if (_statusText != null && !string.IsNullOrWhiteSpace(message))
                _statusText.Text = message;
            if (_detailText != null && severity >= 2)
            {
                _detailText.SetTextColor(Color.ParseColor("#F87171"));
                _detailText.Text = message;
            }
        });
    }

    public void Dismiss()
    {
        if (_dismissed) return;
        _dismissed = true;
        _activity.RunOnUiThread(() =>
        {
            if (_overlay?.Parent is ViewGroup vg)
                vg.RemoveView(_overlay);
            NativeLoadingInput.SetBlocked(false);
        });
    }
}
