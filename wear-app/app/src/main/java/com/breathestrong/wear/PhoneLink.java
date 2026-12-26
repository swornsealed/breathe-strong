package com.breathestrong.wear;

import android.content.Context;
import android.content.SharedPreferences;
import android.os.Handler;
import android.os.Looper;

import org.json.JSONArray;
import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Locale;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

/**
 * Tells the Breathe Strong program that a session was finished. The same link as the Garmin app
 * (garmin-app/source/PhoneLink.mc): the watch has no sign-in. Linking gives it a long key, fetched once with the
 * four-digit code the program shows. With that key it can leave a "session done" note and read the plan the
 * program left for it, and nothing else. Notes wait on the watch until it is online.
 */
final class PhoneLink {

    interface Paired { void result(String r); }   // "ok", "wrong" or "nophone"
    interface Planned { void plan(String what); } // "imt", "routine" or "sing"

    private static final String BASE = "https://firestore.googleapis.com/v1/projects/breathe-strong-a0c3a/databases/(default)/documents/";

    private final SharedPreferences store;
    private final ExecutorService io = Executors.newSingleThreadExecutor();
    private final Handler main = new Handler(Looper.getMainLooper());
    private boolean asking;

    PhoneLink(Context c) {
        store = c.getSharedPreferences("link", Context.MODE_PRIVATE);
    }

    boolean linked() {
        return store.getString("k", null) != null;
    }

    String numbers() {
        return store.getString("m", null);
    }

    private static String today() {
        return new SimpleDateFormat("yyyy-MM-dd", Locale.US).format(new Date());
    }

    // ---- linking --------------------------------------------------------

    void pair(final String code, final Paired cb) {
        io.execute(() -> {
            String r = "nophone";
            try {
                Reply a = http("GET", BASE + "watchpair/" + code, null);
                if (a.code == 200 && a.body != null) {
                    String k = a.body.getJSONObject("fields").getJSONObject("k").getString("stringValue");
                    JSONArray q = new JSONArray();
                    q.put(new JSONArray().put("hello").put(""));
                    store.edit().putString("k", k).putString("q", q.toString()).apply();
                    r = "ok";
                } else if (a.code == 403 || a.code == 404 || a.code == 400) {
                    r = "wrong";
                }
            } catch (Exception e) {
                // offline, or an answer that is not a key: "nophone"
            }
            final String out = r;
            main.post(() -> cb.result(out));
            if (out.equals("ok")) sendWaiting();
        });
    }

    // ---- the plan the program leaves ("Do it on my watch") ---------------

    void askPlan(final Planned cb) {
        final String k = store.getString("k", null);
        if (k == null || asking) return;
        asking = true;
        io.execute(() -> {
            try {
                Reply a = http("GET", BASE + "watch/" + k + "/plan/next", null);
                if (a.code == 200 && a.body != null && a.body.has("fields")) {
                    JSONObject f = a.body.getJSONObject("fields");
                    // his own airway numbers: kept for every later routine, however it is started
                    if (f.has("m") && f.getJSONObject("m").has("stringValue")) {
                        store.edit().putString("m", f.getJSONObject("m").getString("stringValue")).apply();
                    }
                    if (f.has("s") && f.has("t") && f.getJSONObject("t").has("integerValue")) {
                        long t = Long.parseLong(f.getJSONObject("t").getString("integerValue"));
                        final String what = f.getJSONObject("s").getString("stringValue");
                        long age = System.currentTimeMillis() / 1000 - t;
                        // only a plan asked for in the last half hour, and only once
                        if (age <= 1800 && age >= -300 && t != store.getLong("t", 0)) {
                            store.edit().putLong("t", t).apply();
                            main.post(() -> cb.plan(what));
                        }
                    }
                }
            } catch (Exception e) {
                // offline: ask again later
            }
            asking = false;
        });
    }

    // ---- notes ----------------------------------------------------------

    /** what: "imt", "routine" or "sing" */
    void done(String what) {
        if (!linked()) return;
        try {
            JSONArray q = new JSONArray(store.getString("q", "[]"));
            if (q.length() < 30) {
                q.put(new JSONArray().put(what).put(today()));
                store.edit().putString("q", q.toString()).apply();
            }
        } catch (Exception e) {
            // a queue that cannot be read is started again
            store.edit().putString("q", "[]").apply();
        }
        send();
    }

    void send() {
        io.execute(this::sendWaiting);
    }

    /** Send the waiting notes, oldest first. Runs on the io thread. */
    private void sendWaiting() {
        try {
            while (true) {
                String k = store.getString("k", null);
                JSONArray q = new JSONArray(store.getString("q", "[]"));
                if (k == null || q.length() == 0) return;
                JSONArray first = q.getJSONArray(0);
                JSONObject fields = new JSONObject().put("s", new JSONObject().put("stringValue", first.getString(0)));
                if (!first.getString(1).isEmpty()) fields.put("d", new JSONObject().put("stringValue", first.getString(1)));
                Reply a = http("POST", BASE + "watch/" + k + "/done", new JSONObject().put("fields", fields));
                if (a.code == 200) {
                    q.remove(0);
                    store.edit().putString("q", q.toString()).apply();
                } else if (a.code == 403 || a.code == 404) {
                    // the program unlinked this watch: forget the key and the notes
                    store.edit().remove("k").remove("q").apply();
                    return;
                } else {
                    return;   // keep the notes for next time
                }
            }
        } catch (Exception e) {
            // offline: keep the notes for next time
        }
    }

    // ---- plumbing -------------------------------------------------------

    private static final class Reply {
        int code;
        JSONObject body;
    }

    private static Reply http(String method, String url, JSONObject body) throws Exception {
        HttpURLConnection c = (HttpURLConnection) new URL(url).openConnection();
        Reply r = new Reply();
        try {
            c.setConnectTimeout(8000);
            c.setReadTimeout(8000);
            c.setRequestMethod(method);
            if (body != null) {
                c.setDoOutput(true);
                c.setRequestProperty("Content-Type", "application/json");
                try (OutputStream o = c.getOutputStream()) {
                    o.write(body.toString().getBytes(StandardCharsets.UTF_8));
                }
            }
            r.code = c.getResponseCode();
            if (r.code == 200) {
                try (InputStream in = c.getInputStream()) {
                    ByteArrayOutputStream b = new ByteArrayOutputStream();
                    byte[] buf = new byte[4096];
                    int n;
                    while ((n = in.read(buf)) > 0) b.write(buf, 0, n);
                    r.body = new JSONObject(b.toString("UTF-8"));
                }
            }
        } finally {
            c.disconnect();
        }
        return r;
    }
}
