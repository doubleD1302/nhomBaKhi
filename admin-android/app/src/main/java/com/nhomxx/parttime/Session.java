package com.nhomxx.parttime;

import android.content.Context;
import android.content.SharedPreferences;

public final class Session {
    private static final String PREF_NAME = "nhomxx_admin_session";
    private static final String KEY_TOKEN = "token";
    private static final String KEY_ROLE = "role";
    private static final String KEY_FULL_NAME = "full_name";
    private static final String KEY_EMAIL = "email";
    private static final String KEY_API_BASE_URL = "api_base_url";

    private final SharedPreferences prefs;

    public Session(Context context) {
        this.prefs = context.getApplicationContext()
                .getSharedPreferences(PREF_NAME, Context.MODE_PRIVATE);
    }

    public void saveLogin(String token, String role, String fullName, String email) {
        prefs.edit()
                .putString(KEY_TOKEN, token)
                .putString(KEY_ROLE, role)
                .putString(KEY_FULL_NAME, fullName)
                .putString(KEY_EMAIL, email)
                .apply();
    }

    public String getToken() {
        return prefs.getString(KEY_TOKEN, "");
    }

    public String getRole() {
        return prefs.getString(KEY_ROLE, "");
    }

    public String getFullName() {
        return prefs.getString(KEY_FULL_NAME, "");
    }

    public String getEmail() {
        return prefs.getString(KEY_EMAIL, "");
    }

    public String getApiBaseUrl() {
        String saved = prefs.getString(KEY_API_BASE_URL, "");
        if (saved == null || saved.trim().isEmpty()) {
            return BuildConfig.API_BASE_URL;
        }
        String normalized = saved.trim();
        return normalized.endsWith("/") ? normalized : normalized + "/";
    }

    public void setApiBaseUrl(String url) {
        if (url == null || url.trim().isEmpty()) {
            prefs.edit().remove(KEY_API_BASE_URL).apply();
            return;
        }
        String normalized = url.trim();
        if (!normalized.endsWith("/")) {
            normalized = normalized + "/";
        }
        prefs.edit().putString(KEY_API_BASE_URL, normalized).apply();
    }

    public boolean isLoggedIn() {
        String token = getToken();
        String role = getRole();
        return token != null && !token.isEmpty()
                && ("QUAN_TRI".equals(role) || "NHA_TUYEN_DUNG".equals(role));
    }

    public boolean isAdmin() {
        return "QUAN_TRI".equals(getRole());
    }

    public boolean isEmployer() {
        return "NHA_TUYEN_DUNG".equals(getRole());
    }

    public void clear() {
        prefs.edit()
                .remove(KEY_TOKEN)
                .remove(KEY_ROLE)
                .remove(KEY_FULL_NAME)
                .remove(KEY_EMAIL)
                .apply();
    }
}
