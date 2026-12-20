// What each session holds. Times are seconds.
//
// The airway routine and humming are lists of moves:
//   [name, word shown while working, reps, hold, rest, one-line reminder]
// A seventh entry of 1 marks a move done one side at a time: the watch
// stops halfway through its reps and says to swap sides.
// The numbers are the program's Foundation routine. The phone app tailors
// reps to the man; the watch cannot see that yet, so it uses these.
module Sessions {

    const NAMES = ["BREATHING", "AIRWAY", "HUMMING"];
    const TIMES = ["8 min", "15 min", "13 min"];

    // Breathing trainer: 5 sets of 6 breaths in, 30 seconds' rest between
    // (a minute felt long; the program uses 30 too).
    const BREATHS_PER_SET = 6;
    const SETS = 5;
    const SET_REST = 30;

    // The pause halfway through a one-sided move, to change sides.
    const SWAP_REST = 6;

    function airway() {
        return [
            ["Tongue\npress", "PRESS", 20, 5, 2, "Roof of mouth"],
            ["Tongue\nslide", "SLIDE", 20, 2, 0, "Tip slides back"],
            ["Tongue\npush-down", "PUSH", 20, 3, 2, "Back of tongue down"],
            ["Spoon\npush", "PUSH", 10, 5, 2, "Tongue into spoon"],
            ["Tongue\nreach", "REACH", 10, 5, 2, "Straight out"],
            ["Soft-palate\nAhh", "AHH", 10, 5, 3, "Gentle Ahh"],
            ["Cheek\npress", "PRESS", 20, 2, 0, "Swap sides halfway", 1],
            ["Head\nlift", "LIFT", 3, 30, 30, "Lie flat, look at toes"],
            ["Chin tuck\npress", "PRESS", 10, 5, 2, "Chin into fist"],
            ["Slow\nbreath out", "BREATHE", 1, 120, 0, "Easy cycles: 4 in, 6 out"]
        ];
    }

    // The airway routine with this man's own numbers, as the phone sent them:
    // "reps,hold,rest" for each move in order, joined by ";". Anything that
    // does not read as ten sensible moves is ignored.
    function airwayFor(numbers) {
        var list = airway();
        if (numbers == null) {
            return list;
        }
        var rows = split(numbers, ";");
        if (rows.size() != list.size()) {
            return list;
        }
        var mine = [];
        for (var i = 0; i < rows.size(); i += 1) {
            var n = split(rows[i], ",");
            if (n.size() != 3) {
                return list;
            }
            var reps = n[0].toNumber();
            var hold = n[1].toNumber();
            var rest = n[2].toNumber();
            if (reps == null || hold == null || rest == null || reps < 1 || reps > 200 || hold < 1 || hold > 600 || rest < 0 || rest > 300) {
                return list;
            }
            mine.add([list[i][0], list[i][1], reps, hold, rest, list[i][5], list[i].size() > 6 ? list[i][6] : 0]);
        }
        return mine;
    }

    function split(text, sep) {
        var out = [];
        var i = text.find(sep);
        while (i != null) {
            out.add(text.substring(0, i));
            text = text.substring(i + 1, text.length());
            i = text.find(sep);
        }
        out.add(text);
        return out;
    }

    function humming() {
        return [
            ["Humming\nslides", "HUM", 1, 60, 0, "Low to high and back"],
            ["Ng-AH", "NG-AH", 1, 120, 0, "Ng, then a big AH"],
            ["Kah-Gah", "KAH-GAH", 1, 90, 0, "Loud, crisp, fast"],
            ["Sirens\non ee", "SIREN", 1, 120, 0, "Lowest to highest"],
            ["Yawn\nand sigh", "YAWN", 1, 60, 0, "Big yawn, long haaa"],
            ["Lip\ntrill", "TRILL", 1, 60, 0, "Flutter lips, slide voice"],
            ["Sing\nout loud", "SING", 1, 300, 0, "Any song, big mouth"]
        ];
    }
}
