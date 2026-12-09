import Toybox.Application;
import Toybox.Communications;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.PersistedContent;
import Toybox.Time;
import Toybox.WatchUi;

// Downloads notes through the phone: latest commit sha -> index.txt -> each new chunk.
class SyncView extends WatchUi.View {

    var status = "Connecting";
    var detail = "Keep your phone nearby";
    var done = false;
    var started = false;
    var sha = null;
    var newIdx = null;
    var todo = [];
    var pos = 0;
    var have = {};

    function initialize() {
        View.initialize();
    }

    function onShow() {
        if (!started) {
            started = true;
            start();
        }
    }

    function user() {
        var u = Application.Properties.getValue("GitHubUser");
        return u == null ? "" : u;
    }

    function repo() {
        var r = Application.Properties.getValue("Repo");
        return r == null ? "" : r;
    }

    function rawBase() {
        return "https://raw.githubusercontent.com/" + user() + "/" + repo() + "/" + sha + "/notes/";
    }

    function textOpts() {
        return {
            :method => Communications.HTTP_REQUEST_METHOD_GET,
            :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_TEXT_PLAIN
        };
    }

    function start() {
        Communications.makeWebRequest(
            "https://api.github.com/repos/" + user() + "/" + repo() + "/git/ref/heads/main",
            null,
            {
                :method => Communications.HTTP_REQUEST_METHOD_GET,
                :headers => {"Accept" => "application/vnd.github+json"},
                :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON
            },
            method(:onRef)
        );
    }

    function onRef(code as Number, data as Null or Dictionary or String or ByteArray or PersistedContent.Iterator) as Void {
        if (code < 0) {
            fail(code);
            return;
        }
        sha = "main";
        if (code == 200 && data instanceof Lang.Dictionary) {
            var obj = data["object"];
            if (obj != null && obj["sha"] != null) {
                sha = obj["sha"];
            }
        }
        // If the GitHub API refused (rate limit etc.) we fall back to the branch,
        // which can be up to ~5 minutes stale but still works.
        setStatus("Reading notes", "");
        Communications.makeWebRequest(rawBase() + "index.txt", null, textOpts(), method(:onIndex));
    }

    function onIndex(code as Number, data as Null or Dictionary or String or ByteArray or PersistedContent.Iterator) as Void {
        if (code != 200 || !(data instanceof Lang.String)) {
            fail(code);
            return;
        }
        newIdx = NotesStore.parseIndex(data);
        if (newIdx == null) {
            failMsg("Sync failed", "Notes file unreadable");
            return;
        }

        // Which chunks does the new index need?
        var need = {};
        var sets = newIdx["s"];
        for (var i = 0; i < sets.size(); i++) {
            var cs = sets[i]["c"];
            for (var j = 0; j < cs.size(); j++) {
                need[cs[j][0]] = true;
            }
        }

        // Free space first: drop chunks the new notes no longer use.
        have = NotesStore.getHave();
        var keys = have.keys();
        for (var k = 0; k < keys.size(); k++) {
            if (!need.hasKey(keys[k])) {
                Application.Storage.deleteValue("c_" + keys[k]);
                have.remove(keys[k]);
            }
        }
        Application.Storage.setValue("have", have);

        var nk = need.keys();
        todo = [];
        for (var k = 0; k < nk.size(); k++) {
            if (!have.hasKey(nk[k])) {
                todo.add(nk[k]);
            }
        }
        pos = 0;
        fetchNext();
    }

    function fetchNext() {
        if (pos >= todo.size()) {
            finish();
            return;
        }
        setStatus("Downloading", (pos + 1).toString() + " of " + todo.size().toString());
        Communications.makeWebRequest(rawBase() + "c/" + todo[pos] + ".txt", null, textOpts(), method(:onChunk));
    }

    function onChunk(code as Number, data as Null or Dictionary or String or ByteArray or PersistedContent.Iterator) as Void {
        if (code != 200 || !(data instanceof Lang.String)) {
            fail(code);
            return;
        }
        var h = todo[pos];
        try {
            Application.Storage.setValue("c_" + h, data);
            have[h] = true;
            Application.Storage.setValue("have", have);
        } catch (e) {
            failMsg("Watch storage full", "Use Sharp text or fewer pages");
            return;
        }
        pos++;
        fetchNext();
    }

    function finish() {
        try {
            Application.Storage.setValue("idx", newIdx);
            Application.Storage.setValue("synced", Time.now().value());
        } catch (e) {
            failMsg("Watch storage full", "Use Sharp text or fewer pages");
            return;
        }
        var n = newIdx["s"].size();
        done = true;
        setStatus("Synced", n.toString() + (n == 1 ? " set" : " sets") + ". Press back.");
    }

    function fail(code) {
        var msg = "Error " + code.toString();
        if (code == -104 || code == -2) {
            msg = "Phone not connected";
        } else if (code == -300) {
            msg = "Timed out, try again";
        } else if (code == 404) {
            msg = "Repo or notes not found";
        } else if (code == 403 || code == 429) {
            msg = "GitHub busy, try later";
        } else if (code == -402 || code == -403) {
            msg = "Response too large";
        }
        failMsg("Sync failed", msg);
    }

    function failMsg(title, msg) {
        done = true;
        setStatus(title, msg);
    }

    function setStatus(s, d) {
        status = s;
        detail = d;
        WatchUi.requestUpdate();
    }

    function onUpdate(dc) {
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();
        var w = dc.getWidth();
        var h = dc.getHeight();
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w / 2, h / 2 - dc.getFontHeight(Graphics.FONT_MEDIUM), Graphics.FONT_MEDIUM, status, Graphics.TEXT_JUSTIFY_CENTER);
        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w / 2, h / 2 + 4, Graphics.FONT_XTINY, detail, Graphics.TEXT_JUSTIFY_CENTER);
    }
}

class SyncDelegate extends WatchUi.BehaviorDelegate {

    var view;

    function initialize(v) {
        BehaviorDelegate.initialize();
        view = v;
    }

    function onBack() {
        fillMenu();
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
        return true;
    }

    function onSelect() {
        if (view.done) {
            return onBack();
        }
        return true;
    }
}
