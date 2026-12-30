package org.sasindia.app;

import android.annotation.SuppressLint;
import android.graphics.Bitmap;
import android.graphics.Color;
import android.net.Uri;
import android.os.Message;
import android.view.Gravity;
import android.view.View;
import android.webkit.CookieManager;
import android.webkit.PermissionRequest;
import android.webkit.RenderProcessGoneDetail;
import android.webkit.ValueCallback;
import android.webkit.WebChromeClient;
import android.webkit.WebResourceError;
import android.webkit.WebResourceRequest;
import android.webkit.WebResourceResponse;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import android.widget.Button;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.ProgressBar;
import android.widget.TextView;

/** One website page area: progress bar, offline screen, and pop-ups used by payments. */
@SuppressLint("ViewConstructor")
class WebPane extends FrameLayout {

    private final MainActivity app;
    private final WebView web;
    private final ProgressBar progress;
    private final LinearLayout offline;
    private WebView popup;
    private boolean failed;

    WebPane(MainActivity app) {
        super(app);
        this.app = app;
        setBackgroundColor(app.getColor(R.color.page));

        web = createWebView();
        addView(web, new LayoutParams(-1, -1));

        offline = buildOffline();
        addView(offline, new LayoutParams(-1, -1));

        progress = new ProgressBar(app, null, android.R.attr.progressBarStyleHorizontal);
        progress.setMax(100);
        addView(progress, new LayoutParams(-1, app.dp(4), Gravity.TOP));
    }

    void load(String url) {
        web.loadUrl(url);
    }

    /** True when this address is open and loaded properly, not an error page. */
    boolean isShowing(String url) {
        return !failed && url.equals(web.getUrl());
    }

    /** Returns false when there is nothing left to go back to. */
    boolean goBack() {
        if (popup != null) {
            if (popup.canGoBack()) popup.goBack();
            else closePopup();
            return true;
        }
        if (offline.getVisibility() != VISIBLE && web.canGoBack()) {
            web.goBack();
            return true;
        }
        return false;
    }

    void pause() {
        web.onPause();
        if (popup != null) popup.onPause();
    }

    void resume() {
        web.onResume();
        if (popup != null) popup.onResume();
    }

    void destroy() {
        closePopup();
        removeView(web);
        web.destroy();
    }

    private LinearLayout buildOffline() {
        LinearLayout box = new LinearLayout(app);
        box.setOrientation(LinearLayout.VERTICAL);
        box.setGravity(Gravity.CENTER);
        box.setPadding(app.dp(32), 0, app.dp(32), 0);
        box.setBackgroundColor(app.getColor(R.color.page));
        box.setClickable(true);
        box.addView(app.text("This page didn't load", 20, R.color.navy, true));
        TextView hint = app.text("Check your internet connection and try again.",
                16, R.color.muted, false);
        hint.setGravity(Gravity.CENTER);
        hint.setPadding(0, app.dp(8), 0, app.dp(20));
        box.addView(hint);
        Button retry = new Button(app);
        retry.setText("Try again");
        retry.setAllCaps(false);
        retry.setOnClickListener(v -> {
            offline.setVisibility(GONE);
            web.reload();
        });
        box.addView(retry, new LinearLayout.LayoutParams(-2, -2));
        box.setVisibility(GONE);
        return box;
    }

    @SuppressLint("SetJavaScriptEnabled")
    private WebView createWebView() {
        WebView w = new WebView(app);
        w.setBackgroundColor(Color.WHITE);
        WebSettings s = w.getSettings();
        s.setJavaScriptEnabled(true);
        s.setDomStorageEnabled(true);
        s.setAllowFileAccess(false);
        s.setAllowContentAccess(true); // files the user picks arrive as content:// links
        s.setMediaPlaybackRequiresUserGesture(false); // live camera preview
        s.setSupportMultipleWindows(true); // bank pages open as pop-ups
        s.setJavaScriptCanOpenWindowsAutomatically(true);
        s.setUserAgentString(s.getUserAgentString() + " SASIndiaApp/1.0");
        CookieManager.getInstance().setAcceptThirdPartyCookies(w, true); // Razorpay frame
        w.setWebViewClient(new Client());
        w.setWebChromeClient(new Chrome());
        w.setDownloadListener((url, agent, disposition, mime, length) -> {
            if (url.startsWith("https://")) app.openOutside(Uri.parse(url));
            else app.toast("This file can't be downloaded in the app. Please use sasindia.org.");
        });
        return w;
    }

    private void closePopup() {
        if (popup == null) return;
        WebView p = popup;
        popup = null;
        removeView(p);
        p.destroy();
    }

    private class Client extends WebViewClient {

        @Override
        public boolean shouldOverrideUrlLoading(WebView view, WebResourceRequest request) {
            Uri uri = request.getUrl();
            String scheme = uri.getScheme() == null ? "" : uri.getScheme().toLowerCase();

            switch (scheme) {
                case "https":
                case "http":
                    break;
                case "about":
                case "blob":
                case "data":
                    return false;
                case "file":
                case "content":
                case "javascript":
                    return true;
                case "intent":
                    app.openIntentLink(view, uri.toString());
                    return true;
                default: // upi:, tel:, mailto:, whatsapp: and the like
                    app.openOutside(uri);
                    return true;
            }

            if (!request.isForMainFrame() || MainActivity.isOwnSite(uri)
                    || MainActivity.hostIs(uri, "razorpay.com")) {
                return false;
            }
            // Links from our pages to other sites go to the browser. Once a payment has
            // moved on to Razorpay or a bank, every redirect must stay in this window.
            String current = view.getUrl();
            boolean fresh = current == null || current.equals("about:blank");
            boolean fromOurPage = !fresh && MainActivity.isOwnSite(Uri.parse(current));
            if ((view == popup && fresh) || (fromOurPage && request.hasGesture())) {
                app.openOutside(uri);
                if (view == popup) post(WebPane.this::closePopup);
                return true;
            }
            return false;
        }

        @Override
        public void onPageStarted(WebView view, String url, Bitmap icon) {
            progress.setVisibility(VISIBLE);
            if (view == web) failed = false;
        }

        @Override
        public void doUpdateVisitedHistory(WebView view, String url, boolean reload) {
            if (view == web) app.onPageChanged(WebPane.this, url);
        }

        @Override
        public void onReceivedHttpError(WebView view, WebResourceRequest request,
                                        WebResourceResponse response) {
            if (view == web && request.isForMainFrame()) failed = true;
        }

        @Override
        public void onPageFinished(WebView view, String url) {
            progress.setVisibility(GONE);
        }

        @Override
        public void onReceivedError(WebView view, WebResourceRequest request,
                                    WebResourceError error) {
            if (view == web && request.isForMainFrame()) {
                failed = true;
                offline.setVisibility(VISIBLE);
            }
        }

        @Override
        public boolean onRenderProcessGone(WebView view, RenderProcessGoneDetail detail) {
            post(() -> app.onPaneCrashed(WebPane.this));
            return true;
        }
    }

    private class Chrome extends WebChromeClient {

        @Override
        public void onProgressChanged(WebView view, int value) {
            progress.setProgress(value);
            progress.setVisibility(value < 100 ? VISIBLE : GONE);
        }

        @Override
        public boolean onCreateWindow(WebView view, boolean dialog, boolean gesture, Message result) {
            closePopup();
            popup = createWebView();
            // Below the progress bar, above the page.
            addView(popup, indexOfChild(progress), new LayoutParams(-1, -1));
            ((WebView.WebViewTransport) result.obj).setWebView(popup);
            result.sendToTarget();
            return true;
        }

        @Override
        public void onCloseWindow(WebView window) {
            if (window == popup) closePopup();
        }

        @Override
        public boolean onShowFileChooser(WebView view, ValueCallback<Uri[]> callback,
                                         FileChooserParams params) {
            return app.pickFile(callback, params);
        }

        @Override
        public void onPermissionRequest(PermissionRequest request) {
            app.askForMedia(request);
        }

        @Override
        public void onPermissionRequestCanceled(PermissionRequest request) {
            app.cancelMedia(request);
        }
    }
}
