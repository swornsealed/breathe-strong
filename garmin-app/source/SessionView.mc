using Toybox.WatchUi;
using Toybox.Graphics as Gfx;
using Toybox.Timer;
using Toybox.Attention;
using Toybox.Lang;

// One screen that changes with the state of the session.
//   MENU     choose a session (black, button tabs)
//   INTRO    the next move, waiting for Start (black, button tabs)
//   WORK     yellow, one word, one big number counting down
//   REST     blue, counting down
//   SWAP     blue, halfway through a one-sided move: change sides
//   COUNT    breathing trainer: yellow, breaths counted by the Start button
//   SETREST  breathing trainer: blue, rest between sets
//   DONE     green
//   CODE     enter the four-digit code the program shows, to link the phone
class SessionView extends WatchUi.View {

    enum { MENU, INTRO, WORK, REST, COUNT, SETREST, DONE, CODE, LINKING, LINKMSG, SWAP }

    const ITEMS = 4;     // three sessions and Link phone
    const NOTES = ["imt", "routine", "sing"];

    const YELLOW = 0xFFAA00;
    const BLUE = 0x55AAFF;
    const GREEN = 0x00AA00;
    const GREY = 0xAAAAAA;
    const DARK = 0x555555;

    var state = MENU;
    var paused = false;
    var pick = 0;        // which session is showing on the menu
    var moves = null;    // the list being worked through (airway or humming)
    var skipped = false;
    var mi = 0;          // which move
    var rep = 0;         // reps finished in this move
    var left = 0;        // seconds left in this hold or rest
    var breaths = 0;     // breathing trainer: breaths counted so far
    var timer = null;
    var link = null;     // tells the phone program what was finished
    var digits = [0, 0, 0, 0];
    var pos = 0;
    var linkMsg = "";
    var linkOk = false;
    var idle = 0;        // seconds spent on the menu

    function initialize() {
        View.initialize();
        link = new PhoneLink();
        link.send();   // anything still waiting from last time
        link.askPlan(method(:planned));   // did he press Do it on my watch?
    }

    function onShow() {
        if (timer == null) {
            timer = new Timer.Timer();
            timer.start(method(:tick), 1000, true);
        }
    }

    function onHide() {
        if (timer != null) {
            timer.stop();
            timer = null;
        }
    }

    // ---- what the buttons do -------------------------------------------

    // Start button (top right), or a tap on a touch watch.
    function select() {
        if (paused) {
            paused = false;
        } else if (state == MENU) {
            begin();
        } else if (state == INTRO) {
            startRep();
        } else if (state == COUNT) {
            breath();
        } else if (state == SETREST) {
            state = COUNT;
            buzz(:work);
        } else if (state == DONE || state == LINKMSG) {
            state = MENU;
        } else if (state == CODE) {
            pos += 1;
            if (pos >= 4) {
                state = LINKING;
                link.pair("" + digits[0] + digits[1] + digits[2] + digits[3], method(:paired));
            }
        } else if (state == LINKING) {
            // waiting for the phone
        } else {
            paused = true;   // WORK or REST
        }
        WatchUi.requestUpdate();
    }

    // Back button (bottom right). False means "leave the app".
    function back() {
        if (state == MENU) {
            return false;
        }
        if (state == CODE && pos > 0) {
            pos -= 1;
        } else if (state == DONE || state == INTRO || state == CODE || state == LINKING || state == LINKMSG || paused) {
            paused = false;
            state = MENU;
        } else {
            paused = true;
        }
        WatchUi.requestUpdate();
        return true;
    }

    // Down button, or a swipe up: next session on the menu, next move in a routine.
    function next() {
        if (state == MENU) {
            pick = (pick + 1) % ITEMS;
        } else if (state == CODE) {
            digits[pos] = (digits[pos] + 9) % 10;
        } else if (state == INTRO || state == WORK || state == REST || state == SWAP) {
            paused = false;
            skipped = true;
            nextMove();
        }
        WatchUi.requestUpdate();
    }

    // Up button, or a swipe down.
    function previous() {
        if (state == MENU) {
            pick = (pick + ITEMS - 1) % ITEMS;
        } else if (state == CODE) {
            digits[pos] = (digits[pos] + 1) % 10;
        }
        WatchUi.requestUpdate();
    }

    // ---- the session ----------------------------------------------------

    function begin() {
        skipped = false;
        mi = 0;
        rep = 0;
        breaths = 0;
        paused = false;
        if (pick == 3) {
            digits = [0, 0, 0, 0];
            pos = 0;
            state = CODE;
        } else if (pick == 0) {
            moves = null;
            state = COUNT;
            buzz(:work);
        } else {
            moves = (pick == 1) ? Sessions.airwayFor(Toybox.Application.Storage.getValue("m")) : Sessions.humming();
            state = INTRO;
        }
    }

    function breath() {
        breaths += 1;
        if (breaths >= Sessions.BREATHS_PER_SET * Sessions.SETS) {
            finish();
        } else if (breaths % Sessions.BREATHS_PER_SET == 0) {
            state = SETREST;
            left = Sessions.SET_REST;
            buzz(:rest);
        }
    }

    function startRep() {
        state = WORK;
        left = moves[mi][3];
        buzz(:work);
    }

    function nextMove() {
        mi += 1;
        rep = 0;
        if (mi >= moves.size()) {
            finish();
        } else {
            state = INTRO;
            buzz(:rest);
        }
    }

    function finish() {
        state = DONE;
        if (!skipped) { link.done(NOTES[pick]); }
        buzz(:done);
    }

    // The phone asked for a session: go straight to it, if nothing is running.
    function planned(what) {
        if (state != MENU) {
            return;
        }
        for (var i = 0; i < NOTES.size(); i += 1) {
            if (NOTES[i].equals(what)) {
                pick = i;
                begin();
                WatchUi.requestUpdate();
            }
        }
    }

    // The phone's answer to the code.
    function paired(result) {
        linkOk = (result == :ok);
        linkMsg = linkOk ? "LINKED" : (result == :wrong ? "WRONG\nCODE" : "NO\nPHONE");
        state = LINKMSG;
        buzz(linkOk ? :done : :rest);
        WatchUi.requestUpdate();
    }

    // Once a second.
    function tick() as Void {
        if (state == MENU) {
            idle += 1;
            if (idle % 10 == 0) {
                link.askPlan(method(:planned));
            }
            return;
        }
        if (paused || !(state == WORK || state == REST || state == SETREST || state == SWAP)) {
            return;
        }
        left -= 1;
        if (left <= 0) {
            if (state == SETREST) {
                state = COUNT;
                buzz(:work);
            } else if (state == WORK && moves[mi].size() > 6 && moves[mi][6] == 1 && moves[mi][2] > 1 && rep + 1 == moves[mi][2] / 2) {
                // halfway through a move done one side at a time
                state = SWAP;
                left = Sessions.SWAP_REST;
                buzz(:done);
            } else if (state == WORK && moves[mi][4] > 0 && rep + 1 < moves[mi][2]) {
                state = REST;
                left = moves[mi][4];
                buzz(:rest);
            } else {
                // end of a rest, or a move with no rest between reps
                rep += 1;
                if (rep >= moves[mi][2]) {
                    nextMove();
                } else {
                    startRep();
                }
            }
        }
        WatchUi.requestUpdate();
    }

    // One long buzz to work, two short to rest, three when it is all done.
    function buzz(kind) {
        if (!(Attention has :vibrate)) {
            return;
        }
        var on = new Attention.VibeProfile(100, kind == :work ? 400 : 150);
        var off = new Attention.VibeProfile(0, 120);
        if (kind == :work) {
            Attention.vibrate([on]);
        } else if (kind == :rest) {
            Attention.vibrate([on, off, on]);
        } else {
            Attention.vibrate([on, off, on, off, on]);
        }
    }

    // ---- drawing --------------------------------------------------------

    function onUpdate(dc) {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;

        if (paused) {
            fill(dc, Gfx.COLOR_BLACK);
            word(dc, cx, h * 0.50, Gfx.FONT_LARGE, "PAUSED", Gfx.COLOR_WHITE);
            tab(dc, true, true, "RESUME", YELLOW, Gfx.COLOR_BLACK);
            tab(dc, false, true, "END", DARK, Gfx.COLOR_WHITE);
        } else if (state == MENU) {
            fill(dc, Gfx.COLOR_BLACK);
            if (pick < 3) {
                word(dc, cx, h * 0.47, Gfx.FONT_LARGE, Sessions.NAMES[pick], Gfx.COLOR_WHITE);
                word(dc, cx, h * 0.63, Gfx.FONT_SMALL, Sessions.TIMES[pick], GREY);
            } else {
                word(dc, cx, h * 0.47, Gfx.FONT_LARGE, link.linked() ? "LINKED" : "LINK PHONE", Gfx.COLOR_WHITE);
                word(dc, cx, h * 0.63, Gfx.FONT_XTINY, link.linked() ? "Start to link again" : "Code is in the app", GREY);
            }
            dots(dc, cx, h * 0.86, ITEMS, pick);
            tab(dc, true, true, "START", YELLOW, Gfx.COLOR_BLACK);
            tab(dc, false, false, "NEXT", DARK, Gfx.COLOR_WHITE);
        } else if (state == INTRO) {
            var m = moves[mi];
            fill(dc, Gfx.COLOR_BLACK);
            word(dc, cx, h * 0.12, Gfx.FONT_TINY, "" + (mi + 1) + " of " + moves.size(), GREY);
            word(dc, cx * 0.92, h * 0.50, Gfx.FONT_LARGE, m[0], Gfx.COLOR_WHITE);
            word(dc, cx, h * 0.86, Gfx.FONT_XTINY, m[5], GREY);
            tab(dc, true, true, "START", YELLOW, Gfx.COLOR_BLACK);
        } else if (state == WORK) {
            fill(dc, YELLOW);
            var cue = moves[mi][1];
            if (pick == 1 && mi == 9) {
                cue = ((moves[mi][3] - left) % 10 < 4) ? "IN" : "OUT";
            }
            word(dc, cx, h * 0.17, Gfx.FONT_LARGE, cue, Gfx.COLOR_BLACK);
            word(dc, cx, h * 0.54, Gfx.FONT_NUMBER_THAI_HOT, clock(left), Gfx.COLOR_BLACK);
            if (moves[mi][2] > 1) {
                word(dc, cx, h * 0.87, Gfx.FONT_SMALL, "" + (rep + 1) + " of " + moves[mi][2], Gfx.COLOR_BLACK);
            }
        } else if (state == REST) {
            fill(dc, BLUE);
            word(dc, cx, h * 0.17, Gfx.FONT_LARGE, "REST", Gfx.COLOR_BLACK);
            word(dc, cx, h * 0.54, Gfx.FONT_NUMBER_THAI_HOT, clock(left), Gfx.COLOR_BLACK);
            word(dc, cx, h * 0.87, Gfx.FONT_SMALL, "" + (rep + 1) + " of " + moves[mi][2], Gfx.COLOR_BLACK);
        } else if (state == SWAP) {
            fill(dc, BLUE);
            word(dc, cx, h * 0.17, Gfx.FONT_LARGE, "SWAP", Gfx.COLOR_BLACK);
            word(dc, cx, h * 0.54, Gfx.FONT_NUMBER_THAI_HOT, clock(left), Gfx.COLOR_BLACK);
            word(dc, cx, h * 0.87, Gfx.FONT_SMALL, "Other side", Gfx.COLOR_BLACK);
        } else if (state == COUNT) {
            fill(dc, YELLOW);
            beside(dc, "BREATHE IN", "+1");
            word(dc, cx, h * 0.58, Gfx.FONT_NUMBER_THAI_HOT, breaths.toString(), Gfx.COLOR_BLACK);
            word(dc, cx, h * 0.87, Gfx.FONT_SMALL, "of " + (Sessions.BREATHS_PER_SET * Sessions.SETS), Gfx.COLOR_BLACK);
            tab(dc, true, true, "+1", Gfx.COLOR_BLACK, Gfx.COLOR_WHITE);
        } else if (state == SETREST) {
            fill(dc, BLUE);
            beside(dc, "REST", "SKIP");
            word(dc, cx, h * 0.58, Gfx.FONT_NUMBER_THAI_HOT, clock(left), Gfx.COLOR_BLACK);
            word(dc, cx, h * 0.87, Gfx.FONT_SMALL, "Set " + (breaths / Sessions.BREATHS_PER_SET + 1) + " next", Gfx.COLOR_BLACK);
            tab(dc, true, true, "SKIP", Gfx.COLOR_BLACK, Gfx.COLOR_WHITE);
        } else if (state == CODE) {
            fill(dc, Gfx.COLOR_BLACK);
            word(dc, cx * 0.75, h * 0.30, Gfx.FONT_SMALL, "CODE", GREY);
            var step = w * 0.17;
            for (var i = 0; i < 4; i += 1) {
                word(dc, cx + (i - 1.5) * step, h * 0.56, Gfx.FONT_NUMBER_MEDIUM, digits[i].toString(), i == pos ? YELLOW : (i < pos ? Gfx.COLOR_WHITE : DARK));
            }
            word(dc, cx, h * 0.84, Gfx.FONT_XTINY, "Up / Down to change", GREY);
            tab(dc, true, true, pos < 3 ? "NEXT" : "OK", YELLOW, Gfx.COLOR_BLACK);
        } else if (state == LINKING) {
            fill(dc, Gfx.COLOR_BLACK);
            word(dc, cx, h * 0.50, Gfx.FONT_LARGE, "LINKING", Gfx.COLOR_WHITE);
        } else if (state == LINKMSG) {
            fill(dc, linkOk ? GREEN : Gfx.COLOR_BLACK);
            word(dc, cx, h * 0.50, Gfx.FONT_LARGE, linkMsg, Gfx.COLOR_WHITE);
        } else {
            fill(dc, GREEN);
            word(dc, cx, h * 0.40, Gfx.FONT_LARGE, skipped ? "PARTIAL" : "DONE", Gfx.COLOR_WHITE);
            word(dc, cx, h * 0.60, Gfx.FONT_SMALL, Sessions.NAMES[pick], Gfx.COLOR_WHITE);
            word(dc, cx, h * 0.80, Gfx.FONT_XTINY, skipped ? "Not counted" : (link.linked() ? "Goes to your phone" : "Tick it off in the app"), Gfx.COLOR_WHITE);
        }
    }

    function fill(dc, colour) {
        dc.setColor(colour, colour);
        dc.clear();
    }

    function word(dc, x, y, font, text, colour) {
        dc.setColor(colour, Gfx.COLOR_TRANSPARENT);
        dc.drawText(x.toNumber(), y.toNumber(), font, text, Gfx.TEXT_JUSTIFY_CENTER | Gfx.TEXT_JUSTIFY_VCENTER);
    }

    // 75 -> "1:15", 8 -> "8"
    function clock(s) {
        if (s < 60) {
            return s.toString();
        }
        return (s / 60).toString() + ":" + (s % 60).format("%02d");
    }

    // A label beside a real button, saying what that button does now.
    // top/right say which button: Start is top right, Back bottom right,
    // Down bottom left.
    function tab(dc, top, right, label, bg, fg) {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var font = Gfx.FONT_TINY;
        var tw = dc.getTextWidthInPixels(label, font) + 22;
        var th = dc.getFontHeight(font) + 4;
        var y = (top ? h * 0.30 : h * 0.70).toNumber();
        // keep the tab inside a round screen at this height
        var inset = (w * 0.07).toNumber();
        var x = right ? w - inset - tw : inset;
        dc.setColor(bg, bg);
        dc.fillRoundedRectangle(x, y - th / 2, tw, th, 8);
        // a small arrow on the button side
        var ax = right ? x + tw - 9 : x + 9;
        var d = right ? 5 : -5;
        dc.setColor(fg, Gfx.COLOR_TRANSPARENT);
        dc.fillPolygon([[ax, y - 6], [ax + d, y], [ax, y + 6]]);
        dc.drawText(right ? x + (tw - 12) / 2 : x + 12 + (tw - 12) / 2, y, font, label, Gfx.TEXT_JUSTIFY_CENTER | Gfx.TEXT_JUSTIFY_VCENTER);
    }

    // A word on the same line as the top-right tab, to its left, in the
    // biggest type that fits between the screen edge and the tab.
    function beside(dc, text, tabLabel) {
        var w = dc.getWidth();
        var inset = (w * 0.07).toNumber();
        var tabW = dc.getTextWidthInPixels(tabLabel, Gfx.FONT_TINY) + 22;
        var room = w - 2 * inset - tabW - 12;
        var fonts = [Gfx.FONT_LARGE, Gfx.FONT_MEDIUM, Gfx.FONT_SMALL, Gfx.FONT_TINY, Gfx.FONT_XTINY];
        var font = fonts[fonts.size() - 1];
        for (var i = 0; i < fonts.size(); i += 1) {
            if (dc.getTextWidthInPixels(text, fonts[i]) <= room) {
                font = fonts[i];
                break;
            }
        }
        word(dc, inset + 6 + room / 2, dc.getHeight() * 0.30, font, text, Gfx.COLOR_BLACK);
    }

    function dots(dc, cx, y, n, on) {
        var gap = 18;
        var x = cx - (n - 1) * gap / 2;
        for (var i = 0; i < n; i += 1) {
            dc.setColor(i == on ? YELLOW : DARK, Gfx.COLOR_TRANSPARENT);
            dc.fillCircle((x + i * gap).toNumber(), y.toNumber(), 5);
        }
    }
}
