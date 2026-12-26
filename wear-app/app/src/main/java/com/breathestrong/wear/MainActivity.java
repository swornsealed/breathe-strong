package com.breathestrong.wear;

import android.app.Activity;
import android.os.Bundle;

public class MainActivity extends Activity {

    private SessionView view;

    @Override
    protected void onCreate(Bundle b) {
        super.onCreate(b);
        view = new SessionView(this);
        setContentView(view);
    }

    @Override
    protected void onResume() {
        super.onResume();
        view.shown();
    }

    @Override
    protected void onPause() {
        view.hidden();
        super.onPause();
    }

    @Override
    public void onBackPressed() {
        if (!view.back()) super.onBackPressed();
    }
}
