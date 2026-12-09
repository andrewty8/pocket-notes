import Toybox.Application;
import Toybox.Lang;

// Storage layout
//   "idx"    {"w" => content width, "s" => [ {"n" => name, "c" => [[hash, height], ...], "p" => [chunk index of each page start]} ]}
//   "c_<h>"  base64 string of one encoded chunk
//   "have"   {hash => true} for every chunk stored
//   "synced" Number, epoch seconds of last full sync
module NotesStore {

    function getIndex() {
        return Application.Storage.getValue("idx");
    }

    function getChunk(hash) {
        return Application.Storage.getValue("c_" + hash);
    }

    function getHave() {
        var h = Application.Storage.getValue("have");
        return h == null ? {} : h;
    }

    // Splits text on "\n".
    function splitLines(text) {
        var out = [];
        var s = text;
        while (true) {
            var i = s.find("\n");
            if (i == null) {
                if (s.length() > 0) {
                    out.add(s);
                }
                break;
            }
            out.add(s.substring(0, i));
            s = s.substring(i + 1, s.length());
        }
        return out;
    }

    // Parses index.txt:
    //   PN1 <width>
    //   S <set name>
    //   P
    //   C <16 hex hash> <height>
    function parseIndex(text) {
        var lines = splitLines(text);
        if (lines.size() == 0 || lines[0].find("PN1 ") != 0) {
            return null;
        }
        var head = lines[0];
        var w = head.substring(4, head.length()).toNumber();
        var sets = [];
        var curC = [] as Array;
        var curP = [] as Array;
        var started = false;
        for (var i = 1; i < lines.size(); i++) {
            var ln = lines[i];
            if (ln.length() < 1) {
                continue;
            }
            var t = ln.substring(0, 1);
            if (t.equals("S")) {
                var name = ln.length() > 2 ? ln.substring(2, ln.length()) : "Untitled";
                curC = [];
                curP = [];
                started = true;
                sets.add({"n" => name, "c" => curC, "p" => curP});
            } else if (t.equals("P") && started) {
                curP.add(curC.size());
            } else if (t.equals("C") && started && ln.length() > 19) {
                var hash = ln.substring(2, 18);
                var h = ln.substring(19, ln.length()).toNumber();
                curC.add([hash, h]);
            }
        }
        return {"w" => w, "s" => sets};
    }
}
