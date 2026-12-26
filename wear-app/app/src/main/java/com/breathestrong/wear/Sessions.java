package com.breathestrong.wear;

import java.util.ArrayList;
import java.util.List;

/**
 * What each session holds. Times are seconds. The same sessions as the Garmin app (garmin-app/source/Sessions.mc):
 * the numbers are the program's Foundation routine, replaced by the man's own when the phone has sent them.
 */
final class Sessions {

    static final String[] NOTES = {"imt", "routine", "sing"};

    // Breathing trainer: 5 sets of 6 breaths in, 30 seconds' rest between.
    static final int BREATHS_PER_SET = 6;
    static final int SETS = 5;
    static final int SET_REST = 30;

    // The pause halfway through a one-sided move, to change sides.
    static final int SWAP_REST = 6;

    static final class Move {
        final String name, word, cue;
        final int reps, hold, rest;
        final boolean sides;

        Move(String name, String word, int reps, int hold, int rest, String cue, boolean sides) {
            this.name = name; this.word = word; this.reps = reps; this.hold = hold; this.rest = rest; this.cue = cue; this.sides = sides;
        }
    }

    private static Move m(String name, String word, int reps, int hold, int rest, String cue) {
        return new Move(name, word, reps, hold, rest, cue, false);
    }

    static List<Move> airway() {
        List<Move> l = new ArrayList<>();
        l.add(m("Tongue\npress", "PRESS", 20, 5, 2, "Roof of mouth"));
        l.add(m("Tongue\nslide", "SLIDE", 20, 2, 1, "Tip slides back"));
        l.add(m("Tongue\npush-down", "PUSH", 20, 3, 2, "Back of tongue down"));
        l.add(m("Spoon\npush", "PUSH", 10, 5, 2, "Tongue into spoon"));
        l.add(m("Tongue\nreach", "REACH", 10, 5, 2, "Straight out"));
        l.add(m("Soft-palate\nAhh", "AHH", 10, 5, 3, "Gentle Ahh"));
        l.add(new Move("Cheek\npress", "PRESS", 20, 2, 0, "Swap sides halfway", true));
        l.add(m("Head\nlift", "LIFT", 3, 30, 30, "Lie flat, look at toes"));
        l.add(m("Chin tuck\npress", "PRESS", 10, 5, 2, "Chin into fist"));
        l.add(m("Slow\nbreath out", "BREATHE", 1, 120, 0, "4 in, 6 out"));
        return l;
    }

    /**
     * The airway routine with this man's own numbers, as the phone sent them: "reps,hold,rest" for each move in
     * order, joined by ";". Anything that does not read as ten sensible moves is ignored.
     */
    static List<Move> airwayFor(String numbers) {
        List<Move> list = airway();
        if (numbers == null) return list;
        String[] rows = numbers.split(";");
        if (rows.length != list.size()) return list;
        List<Move> mine = new ArrayList<>();
        for (int i = 0; i < rows.length; i++) {
            String[] n = rows[i].split(",");
            if (n.length != 3) return list;
            try {
                int reps = Integer.parseInt(n[0].trim()), hold = Integer.parseInt(n[1].trim()), rest = Integer.parseInt(n[2].trim());
                if (reps < 1 || reps > 200 || hold < 1 || hold > 600 || rest < 0 || rest > 300) return list;
                Move b = list.get(i);
                mine.add(new Move(b.name, b.word, reps, hold, rest, b.cue, b.sides));
            } catch (NumberFormatException e) {
                return list;
            }
        }
        return mine;
    }

    static List<Move> humming() {
        List<Move> l = new ArrayList<>();
        l.add(m("Humming\nslides", "HUM", 1, 60, 0, "Low to high and back"));
        l.add(m("Ng-AH", "NG-AH", 1, 120, 0, "Ng, then a big AH"));
        l.add(m("Kah-Gah", "KAH-GAH", 1, 90, 0, "Loud, crisp, fast"));
        l.add(m("Sirens\non ee", "SIREN", 1, 120, 0, "Lowest to highest"));
        l.add(m("Yawn\nand sigh", "YAWN", 1, 60, 0, "Big yawn, long haaa"));
        l.add(m("Lip\ntrill", "TRILL", 1, 60, 0, "Flutter lips, slide voice"));
        l.add(m("Sing\nout loud", "SING", 1, 300, 0, "Any song, big mouth"));
        return l;
    }

    private Sessions() {}
}
