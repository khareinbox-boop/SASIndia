package org.sasindia.app;

import android.app.Activity;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.content.res.ColorStateList;
import android.graphics.Color;
import android.graphics.Insets;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.graphics.drawable.RippleDrawable;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.view.WindowInsets;
import android.webkit.PermissionRequest;
import android.webkit.ValueCallback;
import android.webkit.WebChromeClient;
import android.webkit.WebView;
import android.widget.FrameLayout;
import android.widget.ImageView;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import android.widget.Toast;

import java.util.ArrayList;
import java.util.List;

/** Native home screen and tab bar around the live pages of sasindia.org. */
public class MainActivity extends Activity {

    static final String SITE = "https://sasindia.org";

    private static final int REQ_FILE = 1;
    private static final int REQ_MEDIA = 2;

    private static final String[] TAB_NAMES = {"Home", "Report", "Track", "Donate", "Contact"};
    private static final String[] TAB_PATHS =
            {null, "/cases/register", "/cases/track", "/donate", "/contact"};
    private static final int[] TAB_ICONS = {R.drawable.ic_home, R.drawable.ic_report,
            R.drawable.ic_track, R.drawable.ic_donate, R.drawable.ic_contact};

    private static final String[][] CATEGORIES = {
            {"Pet negligence", "/report/pet-negligence"},
            {"Illegal breeding & selling", "/report/illegal-breeding-selling"},
            {"Relocation", "/report/relocation"},
            {"Feeder harassment", "/report/feeder-harassment"},
            {"Pet parent harassment", "/report/pet-parent-harassment"},
            {"Illegal transportation", "/report/illegal-transportation"},
            {"Illegal slaughter", "/report/illegal-slaughter"},
            {"Illegal hitting or killing", "/report/illegal-hitting-or-killing"},
    };
    private static final String[][] JOIN = {
            {"Join as a volunteer", "/volunteer"},
            {"Apply as an intern", "/intern"},
            {"Merchandise store", "/store"},
    };
    private static final String[][] INFO = {
            {"About SAS India", "/about"},
            {"Where we work", "/presence"},
            {"FAQ", "/faq"},
            {"Case reporting policy", "/policies/case-reporting"},
            {"Privacy policy", "/policies/privacy"},
            {"Terms & conditions", "/policies/terms"},
            {"Refund policy", "/policies/refund"},
    };

    private FrameLayout content;
    private View home;
    private final TextView[] tabs = new TextView[TAB_NAMES.length];
    /** One pane per tab, so a half-filled case form survives a tab switch. Index 0 is
     *  the pane for pages opened from the home screen. */
    private final WebPane[] panes = new WebPane[TAB_NAMES.length];
    private int currentTab = 0;

    private ValueCallback<Uri[]> fileCallback;
    private PermissionRequest pendingMedia;

    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);

        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setBackgroundColor(getColor(R.color.navy));

        content = new FrameLayout(this);
        content.setBackgroundColor(getColor(R.color.page));
        root.addView(content, new LinearLayout.LayoutParams(-1, 0, 1f));

        LinearLayout bar = new LinearLayout(this);
        bar.setBackgroundColor(getColor(R.color.navy));
        for (int i = 0; i < TAB_NAMES.length; i++) {
            final int index = i;
            TextView t = text(TAB_NAMES[i], 12, R.color.tab_off, false);
            t.setGravity(Gravity.CENTER);
            t.setSingleLine(true);
            t.setCompoundDrawablesWithIntrinsicBounds(0, TAB_ICONS[i], 0, 0);
            t.setCompoundDrawablePadding(dp(2));
            t.setPadding(0, dp(8), 0, dp(8));
            t.setBackground(new RippleDrawable(
                    ColorStateList.valueOf(0x33FFFFFF), null, new GradientDrawable()));
            t.setOnClickListener(v -> onTabTapped(index));
            tabs[i] = t;
            bar.addView(t, new LinearLayout.LayoutParams(0, -2, 1f));
        }
        root.addView(bar, new LinearLayout.LayoutParams(-1, -2));

        // Android 15+ draws behind the system bars; keep everything clear of them.
        if (Build.VERSION.SDK_INT >= 30) {
            root.setOnApplyWindowInsetsListener((v, insets) -> {
                Insets i = insets.getInsets(WindowInsets.Type.systemBars()
                        | WindowInsets.Type.displayCutout() | WindowInsets.Type.ime());
                v.setPadding(i.left, i.top, i.right, i.bottom);
                return WindowInsets.CONSUMED;
            });
        }

        home = buildHome();
        content.addView(home, new FrameLayout.LayoutParams(-1, -1));
        setContentView(root);
        showTab(0);
    }

    // ---- Tabs -----------------------------------------------------------------

    private void onTabTapped(int index) {
        if (index == 0) closeHomePane();
        showTab(index);
    }

    private void showTab(int index) {
        currentTab = index;
        if (index != 0 && panes[index] == null) panes[index] = addPane(TAB_PATHS[index]);
        home.setVisibility(index == 0 && panes[0] == null ? View.VISIBLE : View.GONE);
        for (int i = 0; i < panes.length; i++) {
            if (panes[i] != null) panes[i].setVisibility(i == index ? View.VISIBLE : View.GONE);
        }
        for (int i = 0; i < tabs.length; i++) {
            int color = getColor(i == index ? R.color.gold : R.color.tab_off);
            tabs[i].setTextColor(color);
            tabs[i].setCompoundDrawableTintList(ColorStateList.valueOf(color));
            tabs[i].setSelected(i == index);
        }
    }

    private WebPane addPane(String path) {
        WebPane pane = new WebPane(this);
        content.addView(pane, new FrameLayout.LayoutParams(-1, -1));
        pane.load(SITE + path);
        return pane;
    }

    private void openFromHome(String path) {
        closeHomePane();
        panes[0] = addPane(path);
        showTab(0);
    }

    private void closeHomePane() {
        if (panes[0] != null) discard(panes[0]);
    }

    private void discard(WebPane pane) {
        for (int i = 0; i < panes.length; i++) if (panes[i] == pane) panes[i] = null;
        content.removeView(pane);
        pane.destroy();
    }

    /** The system killed this page's renderer (usually low memory). */
    void onPaneCrashed(WebPane pane) {
        if (isFinishing() || isDestroyed()) return;
        discard(pane);
        toast("The page was closed to free up memory. Please open it again.");
        showTab(0);
    }

    @Override
    public void onBackPressed() {
        WebPane pane = panes[currentTab];
        if (pane != null && pane.goBack()) return;
        if (currentTab != 0 || panes[0] != null) {
            if (currentTab == 0) closeHomePane();
            showTab(0);
        } else {
            super.onBackPressed();
        }
    }

    @Override
    protected void onPause() {
        for (WebPane p : panes) if (p != null) p.pause();
        super.onPause();
    }

    @Override
    protected void onResume() {
        super.onResume();
        for (WebPane p : panes) if (p != null) p.resume();
    }

    @Override
    protected void onDestroy() {
        for (WebPane p : panes) if (p != null) p.destroy();
        super.onDestroy();
    }

    // ---- Home screen ----------------------------------------------------------

    private View buildHome() {
        LinearLayout page = new LinearLayout(this);
        page.setOrientation(LinearLayout.VERTICAL);

        LinearLayout hero = new LinearLayout(this);
        hero.setOrientation(LinearLayout.VERTICAL);
        hero.setGravity(Gravity.CENTER_HORIZONTAL);
        hero.setBackgroundColor(getColor(R.color.navy));
        hero.setPadding(dp(20), dp(20), dp(20), dp(28));

        ImageView logo = new ImageView(this);
        logo.setImageResource(R.drawable.logo);
        logo.setContentDescription("SAS India, Society for Animal Safety");
        hero.addView(logo, new LinearLayout.LayoutParams(dp(170), dp(141)));

        TextView title = text("Report animal cruelty in India", 22, android.R.color.white, true);
        title.setGravity(Gravity.CENTER);
        title.setPadding(0, dp(16), 0, dp(4));
        hero.addView(title);
        TextView tag = text("Protecting Animals. Enforcing Justice.", 15, R.color.gold, false);
        tag.setGravity(Gravity.CENTER);
        hero.addView(tag);

        hero.addView(button("Report a case", R.color.gold, R.color.navy, v -> showTab(1)),
                margins(20));
        hero.addView(button("Track my case", R.color.indigo, android.R.color.white,
                v -> showTab(2)), margins(10));
        hero.addView(button("Donate", R.color.indigo, android.R.color.white,
                v -> showTab(3)), margins(10));
        page.addView(hero);

        LinearLayout lists = new LinearLayout(this);
        lists.setOrientation(LinearLayout.VERTICAL);
        lists.setPadding(dp(16), dp(4), dp(16), dp(24));
        addList(lists, "What are you reporting?", CATEGORIES);
        addList(lists, "Get involved", JOIN);

        LinearLayout call = card(lists, "Talk to us");
        addRow(call, "Call +91 91685 66660",
                v -> openOutside(Uri.parse("tel:+919168566660")), false);
        addRow(call, "Email mail.sasindia@gmail.com",
                v -> openOutside(Uri.parse("mailto:mail.sasindia@gmail.com")), true);

        addList(lists, "About & policies", INFO);
        page.addView(lists);

        ScrollView scroll = new ScrollView(this);
        scroll.setBackgroundColor(getColor(R.color.page));
        scroll.addView(page);
        return scroll;
    }

    private void addList(LinearLayout parent, String heading, String[][] items) {
        LinearLayout box = card(parent, heading);
        for (int i = 0; i < items.length; i++) {
            final String path = items[i][1];
            addRow(box, items[i][0], v -> openFromHome(path), i > 0);
        }
    }

    private LinearLayout card(LinearLayout parent, String heading) {
        TextView h = text(heading, 17, R.color.navy, true);
        h.setPadding(dp(4), dp(24), dp(4), dp(10));
        if (Build.VERSION.SDK_INT >= 28) h.setAccessibilityHeading(true);
        parent.addView(h);

        LinearLayout box = new LinearLayout(this);
        box.setOrientation(LinearLayout.VERTICAL);
        GradientDrawable bg = rounded(Color.WHITE, 12);
        bg.setStroke(dp(1), getColor(R.color.line));
        box.setBackground(bg);
        box.setClipToOutline(true);
        parent.addView(box, new LinearLayout.LayoutParams(-1, -2));
        return box;
    }

    private void addRow(LinearLayout box, String label, View.OnClickListener action,
                        boolean divider) {
        if (divider) {
            View line = new View(this);
            line.setBackgroundColor(getColor(R.color.line));
            box.addView(line, new LinearLayout.LayoutParams(-1, dp(1)));
        }
        TextView row = text(label, 16, R.color.navy, false);
        row.setGravity(Gravity.CENTER_VERTICAL);
        row.setMinHeight(dp(52));
        row.setPadding(dp(16), dp(12), dp(16), dp(12));
        row.setBackground(new RippleDrawable(ColorStateList.valueOf(0x22090D4E), null,
                new GradientDrawable()));
        row.setOnClickListener(action);
        box.addView(row, new LinearLayout.LayoutParams(-1, -2));
    }

    private TextView button(String label, int bg, int fg, View.OnClickListener action) {
        TextView b = text(label, 17, fg, true);
        b.setGravity(Gravity.CENTER);
        b.setMinHeight(dp(52));
        b.setPadding(dp(16), dp(10), dp(16), dp(10));
        b.setBackground(new RippleDrawable(ColorStateList.valueOf(0x33FFFFFF),
                rounded(getColor(bg), 26), null));
        b.setOnClickListener(action);
        return b;
    }

    private LinearLayout.LayoutParams margins(int top) {
        LinearLayout.LayoutParams p = new LinearLayout.LayoutParams(-1, -2);
        p.topMargin = dp(top);
        return p;
    }

    private GradientDrawable rounded(int color, int radius) {
        GradientDrawable d = new GradientDrawable();
        d.setColor(color);
        d.setCornerRadius(dp(radius));
        return d;
    }

    TextView text(String s, int sp, int colorRes, boolean bold) {
        TextView t = new TextView(this);
        t.setText(s);
        t.setTextSize(sp);
        t.setTextColor(getColor(colorRes));
        if (bold) t.setTypeface(Typeface.DEFAULT_BOLD);
        return t;
    }

    int dp(int v) {
        return Math.round(v * getResources().getDisplayMetrics().density);
    }

    void toast(String s) {
        Toast.makeText(this, s, Toast.LENGTH_LONG).show();
    }

    // ---- Links that belong to other apps ----------------------------------------

    /** Opens browsers, dialler, mail and UPI apps. Returns false if nothing can handle it. */
    boolean openOutside(Uri uri) {
        try {
            Intent i = new Intent(Intent.ACTION_VIEW, uri);
            i.addCategory(Intent.CATEGORY_BROWSABLE);
            String scheme = uri.getScheme();
            if ("tel".equals(scheme)) i = new Intent(Intent.ACTION_DIAL, uri);
            if ("mailto".equals(scheme)) i = new Intent(Intent.ACTION_SENDTO, uri);
            startActivity(i);
            return true;
        } catch (RuntimeException e) {
            toast("No app on this phone can open that.");
            return false;
        }
    }

    /** intent:// links, used by some UPI apps. Falls back to the web page they name. */
    void openIntentLink(WebView view, String url) {
        String fallback = null;
        try {
            Intent i = Intent.parseUri(url, Intent.URI_INTENT_SCHEME);
            fallback = i.getStringExtra("browser_fallback_url");
            // A web page may only reach what a browser could reach.
            i.addCategory(Intent.CATEGORY_BROWSABLE);
            i.setComponent(null);
            i.setSelector(null);
            startActivity(i);
        } catch (Exception e) {
            if (fallback != null && fallback.startsWith("https://")) view.loadUrl(fallback);
            else toast("That app is not installed on this phone.");
        }
    }

    // ---- File picker ------------------------------------------------------------

    boolean pickFile(ValueCallback<Uri[]> callback, WebChromeClient.FileChooserParams params) {
        if (fileCallback != null) fileCallback.onReceiveValue(null);
        fileCallback = callback;
        try {
            Intent i = params.createIntent();
            if (params.getMode() == WebChromeClient.FileChooserParams.MODE_OPEN_MULTIPLE) {
                i.putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true);
            }
            startActivityForResult(i, REQ_FILE);
            return true;
        } catch (RuntimeException e) {
            fileCallback = null;
            toast("No file picker is available on this phone.");
            return false;
        }
    }

    @Override
    protected void onActivityResult(int request, int result, Intent data) {
        super.onActivityResult(request, result, data);
        if (request != REQ_FILE || fileCallback == null) return;
        Uri[] files = null;
        if (result == RESULT_OK && data != null) {
            if (data.getClipData() != null) {
                files = new Uri[data.getClipData().getItemCount()];
                for (int i = 0; i < files.length; i++) {
                    files[i] = data.getClipData().getItemAt(i).getUri();
                }
            } else if (data.getData() != null) {
                files = new Uri[]{data.getData()};
            }
        }
        fileCallback.onReceiveValue(files);
        fileCallback = null;
    }

    // ---- Camera and microphone for the case video ----------------------------------

    void askForMedia(PermissionRequest request) {
        if (!isOwnSite(request.getOrigin())) {
            request.deny();
            return;
        }
        List<String> missing = new ArrayList<>();
        for (String r : request.getResources()) {
            String p = androidPermission(r);
            if (p != null && checkSelfPermission(p) != PackageManager.PERMISSION_GRANTED) {
                missing.add(p);
            }
        }
        if (missing.isEmpty()) {
            grantAllowed(request);
            return;
        }
        if (pendingMedia != null) pendingMedia.deny();
        pendingMedia = request;
        requestPermissions(missing.toArray(new String[0]), REQ_MEDIA);
    }

    void cancelMedia(PermissionRequest request) {
        if (pendingMedia == request) pendingMedia = null;
    }

    @Override
    public void onRequestPermissionsResult(int code, String[] names, int[] results) {
        super.onRequestPermissionsResult(code, names, results);
        if (code != REQ_MEDIA || pendingMedia == null) return;
        PermissionRequest request = pendingMedia;
        pendingMedia = null;
        grantAllowed(request);
    }

    private void grantAllowed(PermissionRequest request) {
        List<String> ok = new ArrayList<>();
        for (String r : request.getResources()) {
            String p = androidPermission(r);
            if (p != null && checkSelfPermission(p) == PackageManager.PERMISSION_GRANTED) ok.add(r);
        }
        if (ok.size() == request.getResources().length) {
            request.grant(ok.toArray(new String[0]));
        } else {
            request.deny();
            toast("Allow camera and microphone in phone Settings > Apps > SAS India to record the video.");
        }
    }

    private static String androidPermission(String resource) {
        if (PermissionRequest.RESOURCE_VIDEO_CAPTURE.equals(resource)) {
            return android.Manifest.permission.CAMERA;
        }
        if (PermissionRequest.RESOURCE_AUDIO_CAPTURE.equals(resource)) {
            return android.Manifest.permission.RECORD_AUDIO;
        }
        return null;
    }

    static boolean isOwnSite(Uri uri) {
        return uri != null && "https".equals(uri.getScheme()) && hostIs(uri, "sasindia.org");
    }

    static boolean hostIs(Uri uri, String domain) {
        String h = uri.getHost();
        return h != null && (h.equalsIgnoreCase(domain)
                || h.toLowerCase(java.util.Locale.ROOT).endsWith("." + domain));
    }
}
