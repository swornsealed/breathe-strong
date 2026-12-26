package com.breathestrong.wear;

import android.app.Activity;
import android.content.Context;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.graphics.Canvas;
import android.graphics.Paint;
import android.graphics.RadialGradient;
import android.graphics.RectF;
import android.graphics.Shader;
import android.graphics.Typeface;
import android.os.Handler;
import android.os.Looper;
import android.os.SystemClock;
import android.os.VibrationEffect;
import android.os.Vibrator;
import android.view.MotionEvent;
import android.view.View;
import android.view.WindowManager;

import java.util.ArrayList;
import java.util.List;

/**
 * One screen that changes with the state of the session, drawn by hand so it looks the same on every round watch.
 *   MENU     choose a session
 *   INTRO    the next move, waiting for Start
 *   WORK     blue ring, one word, one big number counting down
 *   REST     grey ring, counting down
 *   SWAP     halfway through a one-sided move: change sides
 *   COUNT    breathing trainer: a tap counts each breath
 *   SETREST  breathing trainer: rest between sets
 *   DONE     green tick
 *   CODE     enter the four-digit code the program shows, to link the watch
 * The watch buzzes once to work, twice to rest and three times when it is all done, so it need not be watched.
 */
final class SessionView extends View {

    private enum S { MENU, INTRO, WORK, REST, SWAP, COUNT, SETREST, DONE, CODE, LINKING, LINKMSG }

    private static final int BLUE = 0xFF3D7FE6, LIGHT = 0xFF8FBBFF, GREY = 0xFFB0B6C1, DARK = 0xFF1C1F26,
            EDGE = 0xFF3A4150, GREEN = 0xFF2E9E5B, WHITE = 0xFFFFFFFF, DEEP = 0xFF1A56B0;

    private final Paint p = new Paint(Paint.ANTI_ALIAS_FLAG);
    private final Paint pic = new Paint(Paint.ANTI_ALIAS_FLAG | Paint.FILTER_BITMAP_FLAG);
    /** Cliff, the program's bloke: standing ready, his lungs alone (so they can fill with a breath), and thumbs up. */
    private final Bitmap cliff, lungs, cliffDone;
    private final Typeface bold = Typeface.create(Typeface.DEFAULT, Typeface.BOLD);
    private final Handler clock = new Handler(Looper.getMainLooper());
    private final PhoneLink link;
    private final Vibrator vib;

    /** What can be tapped on the screen as it is drawn now. */
    private final List<RectF> spots = new ArrayList<>();
    private final List<Runnable> acts = new ArrayList<>();

    private S state = S.MENU;
    private boolean paused, skipped, showing, linkOk;
    private int pick;                 // 0 breathing, 1 airway, 2 humming
    private List<Sessions.Move> moves;
    private int mi, rep, breaths;
    private long endAt, total, remain; // the running hold or rest, in milliseconds
    private final int[] digits = new int[4];
    private int pos;
    private String linkMsg = "";
    private long lastAsk;

    private final Runnable tick = new Runnable() {
        @Override
        public void run() {
            if (!showing) return;
            step();
            invalidate();
            clock.postDelayed(this, (timed() || state == S.COUNT) && !paused ? 50 : 1000);
        }
    };

    SessionView(Context c) {
        super(c);
        link = new PhoneLink(c);
        vib = (Vibrator) c.getSystemService(Context.VIBRATOR_SERVICE);
        cliff = BitmapFactory.decodeResource(c.getResources(), R.drawable.cliff);
        lungs = BitmapFactory.decodeResource(c.getResources(), R.drawable.cliff_lungs);
        cliffDone = BitmapFactory.decodeResource(c.getResources(), R.drawable.cliff_done);
        setBackgroundColor(0xFF000000);
        link.send();   // anything still waiting from last time
    }

    void shown() {
        showing = true;
        clock.removeCallbacks(tick);
        clock.post(tick);
        ask();
    }

    void hidden() {
        showing = false;
        clock.removeCallbacks(tick);
        // a hold cannot run with the watch face showing: it waits, paused
        if (timed() && !paused) pause();
    }

    private boolean timed() {
        return state == S.WORK || state == S.REST || state == S.SWAP || state == S.SETREST;
    }

    private void ask() {
        lastAsk = SystemClock.elapsedRealtime();
        link.askPlan(this::planned);
    }

    // ---- the session ----------------------------------------------------

    private void begin(int which) {
        pick = which;
        skipped = false;
        paused = false;
        mi = 0;
        rep = 0;
        breaths = 0;
        if (which == 0) {
            moves = null;
            go(S.COUNT);
            buzz(1);
        } else {
            moves = which == 1 ? Sessions.airwayFor(link.numbers()) : Sessions.humming();
            go(S.INTRO);
        }
    }

    private void go(S s) {
        state = s;
        Activity a = (Activity) getContext();
        if (s == S.MENU || s == S.DONE || s == S.LINKMSG) a.getWindow().clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        else a.getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        invalidate();
    }

    private void run(S s, int seconds) {
        total = seconds * 1000L;
        endAt = SystemClock.elapsedRealtime() + total;
        go(s);
    }

    private void breath() {
        breaths++;
        if (breaths >= Sessions.BREATHS_PER_SET * Sessions.SETS) {
            finish();
        } else if (breaths % Sessions.BREATHS_PER_SET == 0) {
            run(S.SETREST, Sessions.SET_REST);
            buzz(2);
        } else {
            invalidate();
        }
    }

    private void startRep() {
        run(S.WORK, moves.get(mi).hold);
        buzz(1);
    }

    private void nextMove() {
        mi++;
        rep = 0;
        paused = false;
        if (mi >= moves.size()) {
            finish();
        } else {
            go(S.INTRO);
            buzz(2);
        }
    }

    private void finish() {
        go(S.DONE);
        if (!skipped) link.done(Sessions.NOTES[pick]);
        buzz(3);
    }

    /** The program asked for a session: go straight to it, if nothing is running. */
    private void planned(String what) {
        if (state != S.MENU) return;
        for (int i = 0; i < Sessions.NOTES.length; i++) if (Sessions.NOTES[i].equals(what)) begin(i);
    }

    private void paired(String r) {
        linkOk = r.equals("ok");
        linkMsg = linkOk ? "Linked" : r.equals("wrong") ? "Wrong code" : "No connection";
        go(S.LINKMSG);
        buzz(linkOk ? 3 : 2);
    }

    private void pause() {
        remain = Math.max(0, endAt - SystemClock.elapsedRealtime());
        paused = true;
        invalidate();
    }

    private void resume() {
        endAt = SystemClock.elapsedRealtime() + remain;
        paused = false;
        clock.removeCallbacks(tick);
        clock.post(tick);
    }

    /** Moves the session on when a hold or rest has run out. */
    private void step() {
        if (state == S.MENU) {
            if (SystemClock.elapsedRealtime() - lastAsk > 10000) ask();
            return;
        }
        if (paused || !timed() || SystemClock.elapsedRealtime() < endAt) return;
        if (state == S.SETREST) {
            go(S.COUNT);
            buzz(1);
            return;
        }
        Sessions.Move m = moves.get(mi);
        if (state == S.WORK && m.sides && m.reps > 1 && rep + 1 == m.reps / 2) {
            // halfway through a move done one side at a time
            run(S.SWAP, Sessions.SWAP_REST);
            buzz(3);
        } else if (state == S.WORK && m.rest > 0 && rep + 1 < m.reps) {
            run(S.REST, m.rest);
            buzz(2);
        } else {
            // end of a rest, or a move with no rest between reps
            rep++;
            if (rep >= m.reps) nextMove();
            else startRep();
        }
    }

    /** The back gesture or button. False means "leave the app". */
    boolean back() {
        if (state == S.MENU) return false;
        if (state == S.CODE && pos > 0) pos--;
        else if (timed() && !paused) pause();
        else {
            paused = false;
            go(S.MENU);
        }
        invalidate();
        return true;
    }

    /** One long buzz to work, two short to rest, three when it is all done. */
    private void buzz(int kind) {
        if (vib == null || !vib.hasVibrator()) return;
        long[] pattern = kind == 1 ? new long[]{0, 400} : kind == 2 ? new long[]{0, 150, 120, 150} : new long[]{0, 150, 120, 150, 120, 150};
        vib.vibrate(VibrationEffect.createWaveform(pattern, -1));
    }

    // ---- touch ----------------------------------------------------------

    @Override
    public boolean onTouchEvent(MotionEvent e) {
        if (e.getAction() != MotionEvent.ACTION_UP) return true;
        for (int i = 0; i < spots.size(); i++) {
            if (spots.get(i).contains(e.getX(), e.getY())) {
                acts.get(i).run();
                invalidate();
                return true;
            }
        }
        // the breathing trainer counts a tap anywhere, so it can be done without looking
        if (state == S.COUNT && !paused) breath();
        return true;
    }

    // ---- drawing --------------------------------------------------------

    private float u;          // one hundredth of the screen's width
    private float cx, cy;

    @Override
    protected void onDraw(Canvas c) {
        spots.clear();
        acts.clear();
        u = Math.min(getWidth(), getHeight()) / 100f;
        cx = getWidth() / 2f;
        cy = getHeight() / 2f;
        if (paused) {
            text(c, "PAUSED", cy - 20 * u, 9, LIGHT, true);
            button(c, "Resume", cy - 1 * u, 62, 19, BLUE, WHITE, 0, this::resume);
            button(c, "End", cy + 22 * u, 46, 15, DARK, LIGHT, BLUE, () -> { paused = false; go(S.MENU); });
            return;
        }
        switch (state) {
            case MENU: {
                picture(c, cliff, cy - 44 * u, 23, 255);
                picture(c, lungs, cy - 44 * u, 23, 255);
                button(c, "Breathing", cy - 10.5f * u, 66, 17, BLUE, WHITE, 0, () -> begin(0));
                button(c, "Airway", cy + 9 * u, 66, 17, BLUE, WHITE, 0, () -> begin(1));
                pill(c, "Humming", cx - 15.5f * u, cy + 27 * u, 29, 11.5f, () -> begin(2));
                pill(c, link.linked() ? "Linked" : "Link", cx + 15.5f * u, cy + 27 * u, 29, 11.5f, () -> { pos = 0; for (int i = 0; i < 4; i++) digits[i] = 0; go(S.CODE); });
                break;
            }
            case INTRO: {
                Sessions.Move m = moves.get(mi);
                String[] n = m.name.split("\n");
                text(c, (mi + 1) + " OF " + moves.size(), cy - 31 * u, 6.5f, LIGHT, true);
                if (n.length > 1) {
                    text(c, n[0], cy - 15 * u, 13, WHITE, true);
                    text(c, n[1], cy - 2 * u, 13, WHITE, true);
                } else {
                    text(c, n[0], cy - 8 * u, 14, WHITE, true);
                }
                text(c, m.cue, cy + 8 * u, 6.5f, GREY, false);
                button(c, "Start", cy + 24 * u, 48, 16, BLUE, WHITE, 0, this::startRep);
                break;
            }
            case WORK: {
                Sessions.Move m = moves.get(mi);
                ring(c, BLUE);
                text(c, m.word, cy - 23 * u, 7.5f, LIGHT, true);
                text(c, clockText(), cy + 4 * u, m.hold >= 60 ? 22 : 30, WHITE, true);
                text(c, m.reps > 1 ? "Rep " + (rep + 1) + " of " + m.reps : m.cue, cy + 13 * u, 6.5f, GREY, false);
                controls(c);
                break;
            }
            case REST: {
                Sessions.Move m = moves.get(mi);
                ring(c, 0xFF5E6673);
                text(c, "REST", cy - 23 * u, 7.5f, GREY, true);
                text(c, clockText(), cy + 4 * u, 30, GREY, true);
                text(c, "Rep " + (rep + 1) + " of " + m.reps, cy + 13 * u, 6.5f, GREY, false);
                controls(c);
                break;
            }
            case SWAP: {
                ring(c, 0xFF5E6673);
                text(c, "SWAP SIDES", cy - 23 * u, 7.5f, LIGHT, true);
                text(c, clockText(), cy + 4 * u, 30, WHITE, true);
                text(c, "Other cheek", cy + 13 * u, 6.5f, GREY, false);
                controls(c);
                break;
            }
            case COUNT: {
                // The trainer's breath is sharp in and easy out; the picture keeps a steady pace to follow:
                // two and a half seconds filling, two and a half emptying.
                float at = (SystemClock.elapsedRealtime() % 5000) / 5000f;
                float fill = (float) (0.5 - 0.5 * Math.cos(at * 2 * Math.PI));
                float r = (25 + 4 * fill) * u;
                p.setStyle(Paint.Style.FILL);
                p.setShader(new RadialGradient(cx, cy - 16 * u, r, 0xFFDBE9FF, BLUE, Shader.TileMode.CLAMP));
                c.drawCircle(cx, cy - 16 * u, r, p);
                p.setShader(null);
                picture(c, cliff, cy - 34 * u, 36, 255);
                picture(c, lungs, cy - 34 * u, 36, (int) (255 * (0.3f + 0.7f * fill)));
                int set = breaths / Sessions.BREATHS_PER_SET + 1, in = breaths % Sessions.BREATHS_PER_SET + 1;
                text(c, at < .5f ? "BREATHE IN" : "BREATHE OUT", cy + 23 * u, 8, WHITE, true);
                text(c, "Breath " + in + " of " + Sessions.BREATHS_PER_SET + " · Set " + set + " of " + Sessions.SETS, cy + 30.5f * u, 5.4f, GREY, false);
                text(c, "Tap after each breath", cy + 37.5f * u, 4.8f, GREY, false);
                break;
            }
            case SETREST: {
                ring(c, 0xFF5E6673);
                text(c, "REST", cy - 23 * u, 7.5f, GREY, true);
                text(c, clockText(), cy + 4 * u, 30, GREY, true);
                text(c, "Set " + (breaths / Sessions.BREATHS_PER_SET + 1) + " of " + Sessions.SETS + " next", cy + 13 * u, 6.5f, GREY, false);
                controls(c);
                break;
            }
            case DONE: {
                if (!skipped) {
                    // the gold glow of a counted session, as on the phone
                    p.setStyle(Paint.Style.FILL);
                    p.setShader(new RadialGradient(cx, cy - 22 * u, 52 * u, 0x80E0A45C, 0x00E0A45C, Shader.TileMode.CLAMP));
                    c.drawCircle(cx, cy - 22 * u, 52 * u, p);
                    p.setShader(null);
                }
                picture(c, cliffDone, cy - 43 * u, 37, 255);
                text(c, "Done", cy + 6 * u, 12, WHITE, true);
                text(c, skipped ? "Not counted: a move was skipped" : link.linked() ? "Sent to your phone" : "Tick it off in the app", cy + 14 * u, skipped ? 5.2f : 6.5f, GREY, false);
                button(c, "Close", cy + 26.5f * u, 46, 14, DARK, LIGHT, BLUE, () -> go(S.MENU));
                break;
            }
            case CODE: {
                text(c, "CODE FROM THE APP", cy - 31 * u, 5.6f, LIGHT, true);
                for (int i = 0; i < 4; i++) {
                    float x = cx + (i - 1.5f) * 15 * u;
                    p.setTextAlign(Paint.Align.CENTER);
                    p.setTypeface(bold);
                    p.setStyle(Paint.Style.FILL);
                    p.setTextSize(17 * u);
                    p.setColor(i == pos ? WHITE : i < pos ? LIGHT : EDGE);
                    c.drawText(i <= pos ? String.valueOf(digits[i]) : "–", x, cy - 10 * u, p);
                    if (i == pos) {
                        p.setColor(BLUE);
                        c.drawRoundRect(x - 5 * u, cy - 7 * u, x + 5 * u, cy - 5.6f * u, u, u, p);
                    }
                }
                pill(c, "–", cx - 27 * u, cy + 9 * u, 22, 17, () -> digits[pos] = (digits[pos] + 9) % 10);
                pill(c, "+", cx + 27 * u, cy + 9 * u, 22, 17, () -> digits[pos] = (digits[pos] + 1) % 10);
                button(c, pos < 3 ? "Next" : "Link", cy + 9 * u, 28, 17, BLUE, WHITE, 0, () -> {
                    if (pos < 3) {
                        pos++;
                    } else {
                        go(S.LINKING);
                        link.pair("" + digits[0] + digits[1] + digits[2] + digits[3], this::paired);
                    }
                });
                text(c, "Settings, Watch and data", cy + 29 * u, 5.2f, GREY, false);
                break;
            }
            case LINKING: {
                text(c, "Linking", cy + 2 * u, 11, WHITE, true);
                break;
            }
            case LINKMSG: {
                text(c, linkMsg, cy - 8 * u, linkOk ? 13 : 9.5f, linkOk ? WHITE : LIGHT, true);
                text(c, linkOk ? "Sessions go to your phone" : "Check the code in the app", cy + 3 * u, 5.6f, GREY, false);
                button(c, "OK", cy + 22 * u, 46, 15, BLUE, WHITE, 0, () -> go(S.MENU));
                break;
            }
        }
    }

    private String clockText() {
        long ms = Math.max(0, endAt - SystemClock.elapsedRealtime());
        int s = (int) ((ms + 999) / 1000);
        return s >= 60 ? (s / 60) + ":" + (s % 60 < 10 ? "0" : "") + (s % 60) : String.valueOf(s);
    }

    private void controls(Canvas c) {
        pill(c, "Pause", cx - 13.5f * u, cy + 26 * u, 25, 12, this::pause);
        pill(c, "Skip", cx + 13.5f * u, cy + 26 * u, 25, 12, () -> { skipped = true; nextMoveOrBreath(); });
    }

    private void nextMoveOrBreath() {
        if (state == S.SETREST) {
            go(S.COUNT);
            buzz(1);
        } else {
            nextMove();
        }
    }

    /** The ring round the edge: full at the start of a hold or rest, empty at its end. */
    private void ring(Canvas c, int colour) {
        float r = 46 * u, w = 4 * u;
        RectF o = new RectF(cx - r, cy - r, cx + r, cy + r);
        p.setStyle(Paint.Style.STROKE);
        p.setStrokeWidth(w);
        p.setStrokeCap(Paint.Cap.ROUND);
        p.setColor(DARK);
        c.drawCircle(cx, cy, r, p);
        float left = total > 0 ? Math.max(0, Math.min(1, (endAt - SystemClock.elapsedRealtime()) / (float) total)) : 0;
        p.setColor(colour);
        if (left > 0) c.drawArc(o, -90, 360 * left, false, p);
    }

    /** A picture centred across the screen: its top and height in hundredths of the screen, alpha 0 to 255. */
    private void picture(Canvas c, Bitmap b, float top, float height, int alpha) {
        if (b == null) return;
        float h = height * u, w = h * b.getWidth() / b.getHeight();
        pic.setAlpha(alpha);
        c.drawBitmap(b, null, new RectF(cx - w / 2, top, cx + w / 2, top + h), pic);
    }

    /** Centred text, its size in hundredths of the screen, shrunk to fit the width if it must. */
    private void text(Canvas c, String s, float baseline, float size, int colour, boolean strong) {
        p.setStyle(Paint.Style.FILL);
        p.setTextAlign(Paint.Align.CENTER);
        p.setTypeface(strong ? bold : Typeface.DEFAULT);
        p.setColor(colour);
        p.setTextSize(size * u);
        // a round screen is narrower away from the middle
        float dy = Math.abs(baseline - size * u * .35f - cy) / (50 * u), room = (float) Math.sqrt(Math.max(.05f, 1 - dy * dy)) * 92 * u;
        float w = p.measureText(s);
        if (w > room) p.setTextSize(size * u * room / w);
        c.drawText(s, cx, baseline, p);
    }

    /** A big centred button: width and height in hundredths of the screen. */
    private void button(Canvas c, String label, float midY, float w, float h, int fill, int ink, int edge, Runnable act) {
        RectF r = new RectF(cx - w * u / 2, midY - h * u / 2, cx + w * u / 2, midY + h * u / 2);
        box(c, r, fill, edge);
        label(c, label, r, h * .42f, ink);
        spots.add(r);
        acts.add(act);
    }

    /** A smaller button placed by its centre. */
    private void pill(Canvas c, String label, float midX, float midY, float w, float h, Runnable act) {
        RectF r = new RectF(midX - w * u / 2, midY - h * u / 2, midX + w * u / 2, midY + h * u / 2);
        box(c, r, DARK, EDGE);
        label(c, label, r, Math.min(h * .46f, 6.2f), WHITE);
        // a little more to hit than is drawn
        RectF hit = new RectF(r);
        hit.inset(-1.5f * u, -2.5f * u);
        spots.add(hit);
        acts.add(act);
    }

    private void box(Canvas c, RectF r, int fill, int edge) {
        float rad = r.height() / 2;
        p.setStyle(Paint.Style.FILL);
        p.setColor(fill);
        c.drawRoundRect(r, rad, rad, p);
        if (edge != 0) {
            p.setStyle(Paint.Style.STROKE);
            p.setStrokeWidth(.6f * u);
            p.setColor(edge);
            c.drawRoundRect(r, rad, rad, p);
        }
    }

    private void label(Canvas c, String s, RectF r, float size, int ink) {
        p.setStyle(Paint.Style.FILL);
        p.setTextAlign(Paint.Align.CENTER);
        p.setTypeface(bold);
        p.setColor(ink);
        p.setTextSize(size * u);
        float w = p.measureText(s), room = r.width() * .86f;
        if (w > room) p.setTextSize(size * u * room / w);
        Paint.FontMetrics f = p.getFontMetrics();
        c.drawText(s, r.centerX(), r.centerY() - (f.ascent + f.descent) / 2, p);
    }
}
