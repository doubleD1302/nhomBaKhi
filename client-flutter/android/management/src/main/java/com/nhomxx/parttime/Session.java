package com.nhomxx.parttime;

import android.app.Activity;
import android.content.Intent;
import android.os.Handler;
import android.os.Looper;

import java.util.ArrayList;
import java.util.LinkedHashSet;
import java.util.Set;

/** Flutter owns the persisted sign-in. Native screens share only this in-memory session. */
public final class Session {
    public static final int LOGGED_OUT = Activity.RESULT_FIRST_USER;
    public static final int EXPIRED = Activity.RESULT_FIRST_USER + 1;

    private static Session current;
    private final Set<ManagementActivity> screens = new LinkedHashSet<>();
    private final String role;
    private final String fullName;
    private final String email;
    final boolean dark;
    final ApiService api;
    final java.util.concurrent.atomic.AtomicLong changes = new java.util.concurrent.atomic.AtomicLong();
    final String site;
    void openPage(Activity owner, String path) {
        try {
            owner.startActivity(new Intent(Intent.ACTION_VIEW, android.net.Uri.parse(site + path)));
        } catch (android.content.ActivityNotFoundException missing) {
            android.widget.Toast.makeText(owner, site + path, android.widget.Toast.LENGTH_LONG).show();
        }
    }

    private Session(String role, String fullName, String email, String token, String url, boolean dark) {
        this.role = role;
        site = url.replaceFirst("/api/?$", "");
        this.fullName = fullName;
        this.email = email;
        this.dark = dark;
        if ((!isAdmin() && !isEmployer()) || token.trim().isEmpty()) {
            throw new IllegalArgumentException("Invalid management session");
        }
        api = ApiClient.create(url.endsWith("/") ? url : url + "/", token,
                () -> new Handler(Looper.getMainLooper()).post(() -> end(EXPIRED)),changes::incrementAndGet);
    }

    public static void launch(Activity host, int request, String role, String fullName,
                              String email, String token, String url, boolean dark) {
        Session next = new Session(role, fullName, email, token, url, dark);
        if (current != null) current.end(Activity.RESULT_CANCELED);
        current = next;
        try {
            host.startActivityForResult(new Intent(host, DashboardActivity.class), request);
        } catch (RuntimeException failure) {
            current = null;
            throw failure;
        }
    }

    static Session current() {
        return current;
    }

    void attach(ManagementActivity screen) {
        screens.add(screen);
    }

    void detach(ManagementActivity screen) {
        screens.remove(screen);
    }

    void end(int result) {
        // A late response from an old request must never close a newer session.
        if (this != current) return;
        current = null;
        ArrayList<ManagementActivity> stack = new ArrayList<>(screens);
        screens.clear();
        for (int i = stack.size() - 1; i >= 0; --i) {
            Activity screen = stack.get(i);
            screen.setResult(result);
            screen.finish();
        }
    }

    public boolean isAdmin() {
        return "QUAN_TRI".equals(role);
    }

    public boolean isEmployer() {
        return "NHA_TUYEN_DUNG".equals(role);
    }

    public String getFullName() {
        return fullName;
    }

    public String getEmail() {
        return email;
    }
}
