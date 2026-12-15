using Toybox.Communications as Comm;
using Toybox.Application.Storage;
using Toybox.Time;
using Toybox.Time.Gregorian;
using Toybox.Lang;

// Tells the Breathe Strong program on the phone that a session was finished.
//
// The watch has no sign-in. Linking gives it a long key (fetched once with
// the four-digit code the program shows). With that key it can leave a
// "session done" note for the program and nothing else. Notes wait on the
// watch until the phone is in reach.
class PhoneLink {

    const BASE = "https://firestore.googleapis.com/v1/projects/breathe-strong-a0c3a/databases/(default)/documents/";

    var busy = false;
    var onPaired = null;   // called with :ok, :wrong or :nophone

    function initialize() {
    }

    function linked() {
        return Storage.getValue("k") != null;
    }

    function today() {
        var i = Gregorian.info(Time.now(), Time.FORMAT_SHORT);
        return i.year.format("%04d") + "-" + i.month.format("%02d") + "-" + i.day.format("%02d");
    }

    // ---- linking --------------------------------------------------------

    function pair(code, callback) {
        onPaired = callback;
        Comm.makeWebRequest(BASE + "watchpair/" + code, null, {
            :method => Comm.HTTP_REQUEST_METHOD_GET,
            :responseType => Comm.HTTP_RESPONSE_CONTENT_TYPE_JSON
        }, method(:gotKey));
    }

    function gotKey(code, data) {
        var result = :nophone;
        if (code == 200 && data != null && data["fields"] != null && data["fields"]["k"] != null) {
            Storage.setValue("k", data["fields"]["k"]["stringValue"]);
            Storage.setValue("q", [["hello", ""]]);
            result = :ok;
            send();
        } else if (code == 403 || code == 404 || code == 400) {
            result = :wrong;
        }
        if (onPaired != null) {
            onPaired.invoke(result);
        }
    }

    // ---- the plan the phone leaves ("Do it on my watch") -----------------

    var onPlan = null;     // called with "imt", "routine" or "sing" when a fresh plan is waiting
    var asking = false;

    function askPlan(callback) {
        var k = Storage.getValue("k");
        if (k == null || asking) {
            return;
        }
        onPlan = callback;
        asking = true;
        Comm.makeWebRequest(BASE + "watch/" + k + "/plan/next", null, {
            :method => Comm.HTTP_REQUEST_METHOD_GET,
            :responseType => Comm.HTTP_RESPONSE_CONTENT_TYPE_JSON
        }, method(:gotPlan));
    }

    function gotPlan(code, data) {
        asking = false;
        if (code != 200 || data == null || data["fields"] == null) {
            return;
        }
        var f = data["fields"];
        // his own airway numbers: kept for every later routine, however it is started
        if (f["m"] != null && f["m"]["stringValue"] != null) {
            Storage.setValue("m", f["m"]["stringValue"]);
        }
        if (f["s"] == null || f["t"] == null || f["t"]["integerValue"] == null) {
            return;
        }
        var t = f["t"]["integerValue"].toNumber();
        var what = f["s"]["stringValue"];
        if (t == null || what == null) {
            return;
        }
        var age = Time.now().value() - t;
        // only a plan asked for in the last half hour, and only once
        if (age > 1800 || age < -300 || t == Storage.getValue("t")) {
            return;
        }
        Storage.setValue("t", t);
        if (onPlan != null) {
            onPlan.invoke(what);
        }
    }

    // ---- notes ----------------------------------------------------------

    // what: "imt", "routine" or "sing"
    function done(what) {
        if (!linked()) {
            return;
        }
        var q = Storage.getValue("q");
        if (q == null) {
            q = [];
        }
        if (q.size() < 30) {
            q.add([what, today()]);
            Storage.setValue("q", q);
        }
        send();
    }

    // Send the oldest waiting note; the reply sends the next.
    function send() {
        var k = Storage.getValue("k");
        var q = Storage.getValue("q");
        if (busy || k == null || q == null || q.size() == 0) {
            return;
        }
        var fields = { "s" => { "stringValue" => q[0][0] } };
        if (!q[0][1].equals("")) {
            fields.put("d", { "stringValue" => q[0][1] });
        }
        busy = true;
        Comm.makeWebRequest(BASE + "watch/" + k + "/done", { "fields" => fields }, {
            :method => Comm.HTTP_REQUEST_METHOD_POST,
            :headers => { "Content-Type" => Comm.REQUEST_CONTENT_TYPE_JSON },
            :responseType => Comm.HTTP_RESPONSE_CONTENT_TYPE_JSON
        }, method(:sent));
    }

    function sent(code, data) {
        busy = false;
        if (code == 200) {
            var q = Storage.getValue("q");
            if (q != null && q.size() > 0) {
                q = q.slice(1, null);
                Storage.setValue("q", q);
            }
            send();
        } else if (code == 403 || code == 404) {
            // the program unlinked this watch: forget the key and the notes
            Storage.deleteValue("k");
            Storage.deleteValue("q");
        }
        // anything else (phone out of reach): keep the notes for next time
    }
}
