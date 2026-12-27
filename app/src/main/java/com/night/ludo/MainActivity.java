package com.night.ludo;
import android.app.Activity;
import android.content.Intent;
import android.app.PendingIntent;
import android.content.pm.PackageInstaller;
import android.net.Uri;
import android.os.Bundle;
import android.speech.tts.TextToSpeech;
import android.webkit.*;
import java.util.Locale;

public class MainActivity extends Activity {
  private WebView web; private TextToSpeech tts; private ValueCallback<Uri[]> picker;
  @Override public void onCreate(Bundle b) {
    super.onCreate(b);
    requestPermissions(new String[]{android.Manifest.permission.RECORD_AUDIO}, 1);
    tts = new TextToSpeech(this, s -> { if (s == TextToSpeech.SUCCESS) tts.setLanguage(new Locale("hi","IN")); });
    web = new WebView(this); setContentView(web);
    getWindow().addFlags(android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
    web.setOverScrollMode(android.view.View.OVER_SCROLL_NEVER); web.setVerticalScrollBarEnabled(false); web.setHapticFeedbackEnabled(false);
    web.setOnLongClickListener(v -> true);
    web.getSettings().setUseWideViewPort(true); web.getSettings().setLoadWithOverviewMode(true);
    WebSettings s = web.getSettings();
    s.setTextZoom(100); s.setJavaScriptEnabled(true); s.setDomStorageEnabled(true); s.setMediaPlaybackRequiresUserGesture(false);
    web.addJavascriptInterface(new Object(){ @JavascriptInterface public void open(String u){ if(u.startsWith("https://")) startActivity(new Intent(Intent.ACTION_VIEW, Uri.parse(u))); }
      @JavascriptInterface public void share(String x){ startActivity(Intent.createChooser(new Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, x), "Share")); }
      @JavascriptInterface public void update(String u){ if(u.startsWith("https://github.com/")) new Thread(() -> install(u)).start(); }
      @JavascriptInterface public String sounds(){ try { return String.join("\n", getAssets().list("sounds")); } catch (Exception e) { return ""; } }
      @JavascriptInterface public void quit(){ finish(); }
      @JavascriptInterface public void say(String t){ Bundle o = new Bundle(); o.putFloat(TextToSpeech.Engine.KEY_PARAM_VOLUME, 0.7f); tts.speak(t, TextToSpeech.QUEUE_ADD, o, "l"); } }, "Android");
    web.setWebViewClient(new WebViewClient(){
      @Override public WebResourceResponse shouldInterceptRequest(WebView v, WebResourceRequest r) {
        if (!"app.local".equals(r.getUrl().getHost())) return null;
        String p = r.getUrl().getPath().substring(1);
        try { return new WebResourceResponse(p.matches("(?i).*[.](mp3|m4a|ogg|wav|opus|aac)") ? "audio/mpeg" : p.endsWith(".js") ? "text/javascript" : "text/html", null, p.equals("index.html") ? page() : getAssets().open(p)); }
        catch (Exception e) { return new WebResourceResponse("text/plain", "utf-8", 404, "Not Found", null, null); }
      }
    });
    web.setWebChromeClient(new WebChromeClient(){
      @Override public void onPermissionRequest(PermissionRequest r) { r.grant(r.getResources()); }
      @Override public boolean onShowFileChooser(WebView v, ValueCallback<Uri[]> cb, FileChooserParams p) {
        picker = cb; startActivityForResult(p.createIntent(), 2); return true; }
    });
    web.setBackgroundColor(0xFF0A3D5C);
    web.loadUrl("https://app.local/index.html");
  }
  @Override protected void onActivityResult(int q, int res, Intent d) {
    if (q == 2 && picker != null) { picker.onReceiveValue(WebChromeClient.FileChooserParams.parseResult(res, d)); picker = null; }
  }
  private void status(String t, boolean fail) { runOnUiThread(() -> web.evaluateJavascript("updStatus('" + t + "'," + fail + ")", null)); }
  private void install(String url) {
    try {
      java.net.HttpURLConnection c = (java.net.HttpURLConnection) new java.net.URL(url).openConnection();
      c.setConnectTimeout(15000); c.setReadTimeout(20000);
      if (c.getResponseCode() != 200) throw new java.io.IOException();
      PackageInstaller pi = getPackageManager().getPackageInstaller();
      int id = pi.createSession(new PackageInstaller.SessionParams(PackageInstaller.SessionParams.MODE_FULL_INSTALL));
      try (PackageInstaller.Session ses = pi.openSession(id)) {
        try (java.io.InputStream in = c.getInputStream(); java.io.OutputStream out = ses.openWrite("apk", 0, -1)) {
          byte[] buf = new byte[65536]; long done = 0, total = c.getContentLength(); int n, last = -1;
          while ((n = in.read(buf)) > 0) { out.write(buf, 0, n); done += n; int p = total > 0 ? (int) (done * 100 / total) : 0; if (p != last) { last = p; status("Download " + p + "%", false); } }
          ses.fsync(out);
        }
        Intent back = new Intent(this, MainActivity.class).setAction("INSTALL");
        ses.commit(PendingIntent.getActivity(this, 0, back, PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_MUTABLE).getIntentSender());
      }
    } catch (Exception e) { status("Download fail, dobara dabao", true); }
  }
  @Override protected void onNewIntent(Intent i) {
    super.onNewIntent(i);
    if (!"INSTALL".equals(i.getAction())) return;
    int st = i.getIntExtra(PackageInstaller.EXTRA_STATUS, -999);
    if (st == PackageInstaller.STATUS_PENDING_USER_ACTION) { status("Install nahi hua to dobara dabao", true); startActivity((Intent) i.getParcelableExtra(Intent.EXTRA_INTENT)); }
    else if (st != PackageInstaller.STATUS_SUCCESS) status("Install nahi hua, dobara dabao", true);
  }
  @Override public void onWindowFocusChanged(boolean f) {
    super.onWindowFocusChanged(f);
    if (f) getWindow().getDecorView().setSystemUiVisibility(android.view.View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY
        | android.view.View.SYSTEM_UI_FLAG_FULLSCREEN | android.view.View.SYSTEM_UI_FLAG_HIDE_NAVIGATION);
  }
  // web auto-sync: UI/game ke badlav bina APK install kiye aate hain
  private static String read(java.io.InputStream in) throws java.io.IOException {
    try (java.io.InputStream i = in) { java.io.ByteArrayOutputStream o = new java.io.ByteArrayOutputStream(); byte[] b = new byte[16384]; int n;
      while ((n = i.read(b)) > 0) o.write(b, 0, n); return o.toString("UTF-8"); }
  }
  private String asset(String n) { try { return read(getAssets().open(n)).trim(); } catch (Exception e) { return ""; } }
  private static int buildNo(String html, String nat) {
    java.util.regex.Matcher m = java.util.regex.Pattern.compile("<!--web:(\\d+):" + nat + "-->").matcher(html.substring(Math.max(0, html.length() - 100)));
    return m.find() ? Integer.parseInt(m.group(1)) : -1;
  }
  private String cached() { try { return read(new java.io.FileInputStream(new java.io.File(getFilesDir(), "web.html"))); } catch (Exception e) { return ""; } }
  private java.io.InputStream page() throws java.io.IOException {
    String nat = asset("native.txt"), c = cached();
    if (!nat.isEmpty() && buildNo(c, nat) > buildNo(asset("index.html"), nat)) return new java.io.ByteArrayInputStream(c.getBytes("UTF-8"));
    return getAssets().open("index.html");
  }
  @Override protected void onResume() {
    super.onResume();
    new Thread(() -> {
      try {
        String repo = asset("repo.txt"), nat = asset("native.txt");
        if (repo.isEmpty() || nat.isEmpty()) return;
        java.net.HttpURLConnection c = (java.net.HttpURLConnection) new java.net.URL("https://github.com/" + repo + "/releases/latest/download/web.html").openConnection();
        c.setConnectTimeout(10000); c.setReadTimeout(20000);
        if (c.getResponseCode() != 200) return;
        String n = read(c.getInputStream());
        if (buildNo(n, nat) <= Math.max(buildNo(cached(), nat), buildNo(asset("index.html"), nat))) return;
        java.io.File tmp = new java.io.File(getFilesDir(), "web.tmp");
        try (java.io.FileOutputStream o = new java.io.FileOutputStream(tmp)) { o.write(n.getBytes("UTF-8")); }
        if (tmp.renameTo(new java.io.File(getFilesDir(), "web.html")))
          runOnUiThread(() -> web.evaluateJavascript("if(!game.className)location.reload()", null));
      } catch (Exception e) { }
    }).start();
  }
  @Override public void onBackPressed() { web.evaluateJavascript("goBack()", null); }
  @Override protected void onDestroy() { tts.shutdown(); web.destroy(); super.onDestroy(); }
}
