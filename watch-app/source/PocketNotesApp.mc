import Toybox.Application;
import Toybox.Lang;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.WatchUi;

// The set menu is kept globally so it can be refreshed in place after a sync.
var gMenu = null;
var gMenuCount = 0;

class PocketNotesApp extends Application.AppBase {

    function initialize() {
        AppBase.initialize();
    }

    function onStart(state) {
    }

    function onStop(state) {
    }

    function getInitialView() {
        gMenu = new WatchUi.Menu2({:title => "Pocket Notes"});
        fillMenu();
        return [gMenu, new SetMenuDelegate()];
    }
}

// Rebuilds the menu items: one per set, then "Sync now".
function fillMenu() {
    if (gMenu == null) {
        return;
    }
    for (var i = gMenuCount - 1; i >= 0; i--) {
        gMenu.deleteItem(i);
    }
    gMenuCount = 0;

    var idx = NotesStore.getIndex();
    if (idx != null) {
        var sets = idx["s"];
        for (var i = 0; i < sets.size(); i++) {
            var s = sets[i];
            var n = s["p"].size();
            var sub = n == 1 ? "1 page" : n.toString() + " pages";
            gMenu.addItem(new WatchUi.MenuItem(s["n"], sub, i, {}));
            gMenuCount++;
        }
    }

    var last = Application.Storage.getValue("synced");
    var syncSub = "No notes yet";
    if (last != null) {
        var info = Gregorian.info(new Time.Moment(last), Time.FORMAT_MEDIUM);
        syncSub = "Last: " + info.month + " " + info.day.toString();
    }
    gMenu.addItem(new WatchUi.MenuItem("Sync now", syncSub, :sync, {}));
    gMenuCount++;
}

class SetMenuDelegate extends WatchUi.Menu2InputDelegate {

    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(item) {
        var id = item.getId();
        if (id == :sync) {
            var sv = new SyncView();
            WatchUi.pushView(sv, new SyncDelegate(sv), WatchUi.SLIDE_LEFT);
        } else {
            var nv = new NotesView(id);
            WatchUi.pushView(nv, new NotesDelegate(nv), WatchUi.SLIDE_LEFT);
        }
    }
}
