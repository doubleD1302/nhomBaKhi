package com.nhomxx.parttime;

import android.os.Bundle;

import androidx.annotation.NonNull;
import androidx.appcompat.app.AppCompatActivity;
import androidx.appcompat.app.AppCompatDelegate;

import com.google.gson.JsonObject;

import java.util.function.Consumer;

import retrofit2.Call;
import retrofit2.Callback;
import retrofit2.Response;

/** Only create role-specific views once Flutter has supplied a verified session. */
abstract class ManagementActivity extends AppCompatActivity {
    protected Session session;
    protected final PhotoStore photos = new PhotoStore(this);

    protected String logoKey() { return "logo:" + session.getEmail(); }

    @Override protected void onActivityResult(int request, int status, android.content.Intent data) {
        if (!photos.result(request, status, data)) super.onActivityResult(request, status, data);
    }

    @Override protected void attachBaseContext(android.content.Context base) {
        super.attachBaseContext(Compact.wrap(base));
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

    void toast(String message) {
        android.widget.Toast.makeText(this, message, android.widget.Toast.LENGTH_SHORT).show();
    }

    private boolean sending;

    /** Gửi một thao tác. Bấm hai lần liên tiếp chỉ gửi một lần, lỗi thì báo cho người dùng. */
    protected <T> void send(Call<T> call, Consumer<T> onDone) {
        if (sending) return;
        sending = true;
        call.enqueue(new Callback<>() {
            @Override public void onResponse(@NonNull Call<T> call, @NonNull Response<T> response) {
                sending = false;
                if (isDestroyed() || response.code() == 401) return;
                if (response.isSuccessful()) onDone.accept(response.body());
                else showToast(ApiClient.extractError(response));
            }
            @Override public void onFailure(@NonNull Call<T> call, @NonNull Throwable error) {
                sending = false;
                if (!isDestroyed()) showToast("Không thể kết nối máy chủ.");
            }
        });
    }

    protected abstract void onReady(Bundle savedInstanceState);

    protected void showToast(String message) {
        toast(message);
    }

    protected static String str(JsonObject obj, String key) {
        return obj.has(key) && !obj.get(key).isJsonNull() ? obj.get(key).getAsString() : "";
    }

    protected static int numInt(JsonObject obj, String key) {
        if (obj.has(key) && !obj.get(key).isJsonNull()) {
            try {
                return obj.get(key).getAsInt();
            } catch (Exception ignored) {
            }
        }
        return 0;
    }

    protected static String formatVnd(long amount) {
        return String.format("%,d đ", amount).replace(',', '.');
    }

    @Override
    protected void onDestroy() {
        if (session != null) session.detach(this);
        super.onDestroy();
    }
}
