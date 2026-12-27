package com.nhomxx.parttime;

import android.os.Bundle;

import androidx.appcompat.app.AppCompatActivity;
import androidx.appcompat.app.AppCompatDelegate;

/** Only create role-specific views once Flutter has supplied a verified session. */
abstract class ManagementActivity extends AppCompatActivity {
    protected Session session;
    protected final PhotoStore photos = new PhotoStore(this);

    protected String logoKey() { return "logo:" + session.getEmail(); }

    @Override protected void onActivityResult(int request, int status, android.content.Intent data) {
        if (!photos.result(request, status, data)) super.onActivityResult(request, status, data);
    }

    @Override
    protected final void onCreate(Bundle savedInstanceState) {
        session = Session.current();
        if (session != null) {
            getDelegate().setLocalNightMode(session.dark
                    ? AppCompatDelegate.MODE_NIGHT_YES : AppCompatDelegate.MODE_NIGHT_NO);
            if (session.isEmployer()) setTheme(R.style.AppTheme_Employer);
        }
        super.onCreate(savedInstanceState);
        // After process death Android may try to restore a detail activity first.
        // Return to Flutter so it can validate the stored token with /auth/me.
        if (session == null || !canOpen(session)) {
            finish();
            return;
        }
        session.attach(this);
        onReady(savedInstanceState);
    }

    protected boolean canOpen(Session session) {
        return session.isAdmin();
    }

    protected abstract void onReady(Bundle savedInstanceState);

    @Override
    protected void onDestroy() {
        if (session != null) session.detach(this);
        super.onDestroy();
    }
}
