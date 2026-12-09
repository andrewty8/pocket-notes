import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.StringUtil;
import Toybox.Timer;
import Toybox.WatchUi;

// Shows one set as a single vertical scroll of pre-rendered chunks.
// Chunks are decoded into small 4-color bitmaps only while on screen.
class NotesView extends WatchUi.View {

    var COLORS = [0x000000, 0x555555, 0xAAAAAA, 0xFFFFFF];

    var name = "";
    var hashes = [];
    var heights = [];
    var tops = [];
    var pageStarts = [];
    var contentW = 0;
    var totalH = 0;
    var scrollY = 0;
    var cache = {};
    var absent = {};
    var timer = null;
    var ticking = false;
    var sw = 0;
    var sh = 0;
    var pad = 0;

    function initialize(setIndex) {
        View.initialize();
        var idx = NotesStore.getIndex();
        if (idx == null || setIndex >= idx["s"].size()) {
            return;
        }
        contentW = idx["w"];
        var s = idx["s"][setIndex];
        name = s["n"];
        var cs = s["c"];
        var y = 0;
        for (var i = 0; i < cs.size(); i++) {
            hashes.add(cs[i][0]);
            heights.add(cs[i][1]);
            tops.add(y);
            y += cs[i][1];
        }
        totalH = y;
        var ps = s["p"];
        for (var i = 0; i < ps.size(); i++) {
            if (ps[i] < tops.size()) {
                pageStarts.add(tops[ps[i]]);
            }
        }
    }

    function onLayout(dc) {
        sw = dc.getWidth();
        sh = dc.getHeight();
        pad = sh * 18 / 100;
    }

    function onHide() {
        if (timer != null) {
            timer.stop();
        }
        ticking = false;
        cache = {};
    }

    function step() {
        return sh * 55 / 100;
    }

    function maxScroll() {
        var m = totalH + pad * 2 - sh;
        return m < 0 ? 0 : m;
    }

    function scrollBy(dy) {
        scrollTo(scrollY + dy);
    }

    function scrollTo(y) {
        var m = maxScroll();
        scrollY = y < 0 ? 0 : (y > m ? m : y);
        WatchUi.requestUpdate();
    }

    function currentPage() {
        var p = 0;
        for (var i = 0; i < pageStarts.size(); i++) {
            if (pageStarts[i] <= scrollY + 2) {
                p = i;
            }
        }
        return p;
    }

    function nextPage() {
        var p = currentPage();
        if (p + 1 < pageStarts.size()) {
            scrollTo(pageStarts[p + 1]);
        } else {
            scrollTo(maxScroll());
        }
    }

    function prevPage() {
        var p = currentPage();
        if (pageStarts.size() > 0 && scrollY > pageStarts[p] + 2) {
            scrollTo(pageStarts[p]);
        } else if (p > 0) {
            scrollTo(pageStarts[p - 1]);
        } else {
            scrollTo(0);
        }
    }

    function getCached(i) {
        var r = cache[i];
        if (r == null) {
            return null;
        }
        if (r has :get) {
            var b = r.get();
            if (b == null) {
                cache.remove(i);
            }
            return b;
        }
        return r;
    }

    // Decodes chunk i into a bitmap. Format: byte = level<<6 | v.
    // Level 1-3 draws v+1 pixels. Level 0 skips v+1 pixels (v<48) or (v-46)*48 pixels.
    function renderChunk(i) {
        var data = NotesStore.getChunk(hashes[i]);
        if (data == null) {
            absent[i] = true;
            return null;
        }
        var bytes = StringUtil.convertEncodedString(data, {
            :fromRepresentation => StringUtil.REPRESENTATION_STRING_BASE64,
            :toRepresentation => StringUtil.REPRESENTATION_BYTE_ARRAY
        }) as ByteArray;
        var w = contentW;
        var h = heights[i];
        var opts = {:width => w, :height => h, :palette => COLORS};
        var ref;
        var bmp;
        if (Graphics has :createBufferedBitmap) {
            ref = Graphics.createBufferedBitmap(opts);
            bmp = ref.get();
        } else {
            ref = new Graphics.BufferedBitmap(opts);
            bmp = ref;
        }
        if (bmp == null) {
            return null;
        }
        var bdc = bmp.getDc();
        bdc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        bdc.clear();

        var x = 0;
        var row = 0;
        var last = -1;
        var n = bytes.size();
        for (var k = 0; k < n; k++) {
            var b = bytes[k];
            var lv = (b >> 6) & 3;
            var v = b & 63;
            if (lv == 0) {
                x += v < 48 ? v + 1 : (v - 46) * 48;
                if (x >= w) {
                    row += x / w;
                    x = x % w;
                }
                continue;
            }
            if (lv != last) {
                bdc.setColor(COLORS[lv], Graphics.COLOR_TRANSPARENT);
                last = lv;
            }
            var len = v + 1;
            while (len > 0) {
                var take = w - x;
                if (take > len) {
                    take = len;
                }
                bdc.fillRectangle(x, row, take, 1);
                x += take;
                len -= take;
                if (x >= w) {
                    x = 0;
                    row++;
                }
            }
        }
        cache[i] = ref;
        return bmp;
    }

    function onTick() {
        ticking = false;
        WatchUi.requestUpdate();
    }

    function onUpdate(dc) {
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();

        if (hashes.size() == 0) {
            dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
            dc.drawText(sw / 2, sh / 2, Graphics.FONT_SMALL, "Empty set", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            return;
        }

        var x0 = (sw - contentW) / 2;
        var budget = 1;
        var pending = false;
        var keep = {};
        for (var i = 0; i < hashes.size(); i++) {
            var y = pad + tops[i] - scrollY;
            if (y + heights[i] <= 0 || y >= sh) {
                continue;
            }
            if (absent.hasKey(i)) {
                dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
                dc.drawText(sw / 2, y, Graphics.FONT_XTINY, "(sync again)", Graphics.TEXT_JUSTIFY_CENTER);
                continue;
            }
            var bmp = getCached(i);
            if (bmp == null) {
                if (budget > 0) {
                    budget--;
                    bmp = renderChunk(i);
                } else {
                    pending = true;
                }
            }
            if (bmp != null) {
                keep[i] = cache[i];
                dc.drawBitmap(x0, y, bmp);
            }
        }
        cache = keep;

        drawChrome(dc);

        if (pending && !ticking) {
            if (timer == null) {
                timer = new Timer.Timer();
            }
            ticking = true;
            timer.start(method(:onTick), 40, false);
        }
    }

    // Scroll position bar on the right edge and page counter at the top.
    function drawChrome(dc) {
        var full = totalH + pad * 2;
        if (full > sh) {
            var top = sh * 30 / 100;
            var len = sh * 40 / 100;
            var thumb = len * sh / full;
            if (thumb < 10) {
                thumb = 10;
            }
            var m = maxScroll();
            var ty = top + (m == 0 ? 0 : (len - thumb) * scrollY / m);
            var bx = sw - 8;
            dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(bx, top, 3, len);
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(bx, ty, 3, thumb);
        }
        if (pageStarts.size() > 1) {
            var label = (currentPage() + 1).toString() + "/" + pageStarts.size().toString();
            dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
            var fh = dc.getFontHeight(Graphics.FONT_XTINY);
            dc.fillRectangle(sw / 2 - 30, 4, 60, fh + 2);
            dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
            dc.drawText(sw / 2, 6, Graphics.FONT_XTINY, label, Graphics.TEXT_JUSTIFY_CENTER);
        }
    }
}

class NotesDelegate extends WatchUi.BehaviorDelegate {

    var view;

    function initialize(v) {
        BehaviorDelegate.initialize();
        view = v;
    }

    // Down button / swipe up: scroll down.
    function onNextPage() {
        view.scrollBy(view.step());
        return true;
    }

    // Up button / swipe down: scroll up.
    function onPreviousPage() {
        view.scrollBy(-view.step());
        return true;
    }

    // Start button / tap: jump to the next page.
    function onSelect() {
        view.nextPage();
        return true;
    }

    // Hold up button: jump back a page.
    function onMenu() {
        view.prevPage();
        return true;
    }
}
