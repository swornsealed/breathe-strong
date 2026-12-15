using Toybox.Application;
using Toybox.WatchUi;

// Breathe Strong on the watch: three guided sessions, run entirely on the
// watch. Yellow screen = work, blue screen = rest, a buzz at every change.
class BreatheStrongApp extends Application.AppBase {

    function initialize() {
        AppBase.initialize();
    }

    function onStart(state) {
    }

    function onStop(state) {
    }

    function getInitialView() {
        var view = new SessionView();
        return [view, new SessionDelegate(view)];
    }
}
