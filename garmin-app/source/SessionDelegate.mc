using Toybox.WatchUi;

// Buttons (and taps and swipes on touch watches) passed to the session.
class SessionDelegate extends WatchUi.BehaviorDelegate {

    var view;

    function initialize(v) {
        BehaviorDelegate.initialize();
        view = v;
    }

    function onSelect() {
        view.select();
        return true;
    }

    function onBack() {
        return view.back();
    }

    function onNextPage() {
        view.next();
        return true;
    }

    function onPreviousPage() {
        view.previous();
        return true;
    }
}
