package com.nhomxx.parttime;

import android.app.Application;
import android.content.Context;
import android.content.res.Configuration;

import androidx.appcompat.app.AppCompatDelegate;

/** Giữ lựa chọn giao diện sáng hoặc tối. Chưa chọn thì theo cài đặt của điện thoại. */
public final class HakiAdmin extends Application {
    private static final String PREFS = "appearance", DARK = "dark";

    @Override public void onCreate() {
        super.onCreate();
        var prefs = getSharedPreferences(PREFS, MODE_PRIVATE);
        if (prefs.contains(DARK)) show(prefs.getBoolean(DARK, false));
    }

    static boolean isDark(Context context) {
        return (context.getResources().getConfiguration().uiMode & Configuration.UI_MODE_NIGHT_MASK)
                == Configuration.UI_MODE_NIGHT_YES;
    }

    static void setDark(Context context, boolean dark) {
        context.getSharedPreferences(PREFS, MODE_PRIVATE).edit().putBoolean(DARK, dark).apply();
        show(dark);
    }

    private static void show(boolean dark) {
        AppCompatDelegate.setDefaultNightMode(dark
                ? AppCompatDelegate.MODE_NIGHT_YES : AppCompatDelegate.MODE_NIGHT_NO);
    }
}
