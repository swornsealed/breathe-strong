// What each session holds. Times are seconds.
//
// The airway routine and humming are lists of moves:
//   [name, word shown while working, reps, hold, rest, one-line reminder]
// The numbers are the program's Foundation routine. The phone app tailors
// reps to the man; the watch cannot see that yet, so it uses these.
module Sessions {

    const NAMES = ["BREATHING", "AIRWAY", "HUMMING"];
    const TIMES = ["8 min", "15 min", "13 min"];

    // Breathing trainer: 5 sets of 6 breaths in, a minute's rest between.
    const BREATHS_PER_SET = 6;
    const SETS = 5;
    const SET_REST = 60;

    function airway() {
        return [
            ["Tongue\npress", "PRESS", 20, 5, 2, "Roof of mouth"],
            ["Tongue\nslide", "SLIDE", 20, 2, 0, "Tip slides back"],
            ["Tongue\npush-down", "PUSH", 20, 3, 2, "Back of tongue down"],
            ["Spoon\npush", "PUSH", 10, 5, 2, "Tongue into spoon"],
            ["Tongue\nreach", "REACH", 10, 5, 2, "Straight out"],
            ["Soft-palate\nAhh", "AHH", 10, 5, 3, "Loud, long Ahh"],
            ["Cheek\npress", "PRESS", 20, 2, 0, "Swap sides halfway"],
            ["Head\nlift", "LIFT", 3, 30, 30, "Lie flat, look at toes"],
            ["Chin tuck\npress", "PRESS", 10, 5, 2, "Chin into fist"],
            ["Slow\nbreath out", "BREATHE", 1, 120, 0, "In 4, out 6 to 8"]
        ];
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
