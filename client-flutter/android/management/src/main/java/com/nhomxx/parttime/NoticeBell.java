package com.nhomxx.parttime;

import android.content.Intent;
import android.os.Handler;
import android.os.Looper;
import android.view.View;
import android.widget.TextView;

import androidx.annotation.NonNull;

import com.google.android.material.snackbar.Snackbar;
import com.google.gson.JsonObject;

import retrofit2.Call;
import retrofit2.Callback;
import retrofit2.Response;

/** Chuông trên trang chủ. Chỉ hỏi máy chủ khi màn hình đang hiện. */
final class NoticeBell {
    private static final long INTERVAL_MS = 20_000;

    private final ManagementActivity host;
    private final View button;
    private final TextView badge;
    private final Runnable onArrived;
    private final Handler handler = new Handler(Looper.getMainLooper());
    private final Runnable tick = this::poll;
    private int lastSeenId = -1;
    private boolean running;

    NoticeBell(ManagementActivity host, Runnable onArrived) {
        this.host = host;
        this.onArrived = onArrived;
        button = host.findViewById(R.id.noticeButton);
        badge = host.findViewById(R.id.noticeBadge);
        button.setOnClickListener(v -> open());
    }

    void start() {
        running = true;
        poll();
    }

    void stop() {
        running = false;
        handler.removeCallbacks(tick);
    }

    private void open() { host.startActivity(new Intent(host, NotificationsActivity.class)); }

    private void poll() {
        handler.removeCallbacks(tick);
        host.session.api.getUnread().enqueue(new Callback<>() {
            @Override public void onResponse(@NonNull Call<JsonObject> call, @NonNull Response<JsonObject> response) {
                if (!running) return;
                if (response.isSuccessful() && response.body() != null) show(response.body());
                handler.postDelayed(tick, INTERVAL_MS);
            }
            @Override public void onFailure(@NonNull Call<JsonObject> call, @NonNull Throwable error) {
                if (running) handler.postDelayed(tick, INTERVAL_MS);
            }
        });
    }

    private void show(JsonObject data) {
        int unread = ReviewActivity.numInt(data, "unread");
        badge.setVisibility(unread == 0 ? View.GONE : View.VISIBLE);
        badge.setText(unread > 99 ? "99+" : String.valueOf(unread));
        button.setContentDescription(unread == 0 ? "Thông báo" : "Thông báo, " + unread + " chưa đọc");

        JsonObject latest = data.has("latest") && data.get("latest").isJsonObject()
                ? data.getAsJsonObject("latest") : null;
        int latestId = latest == null ? 0 : ReviewActivity.numInt(latest, "id");
        // Lần đầu chỉ ghi mốc, không báo lại thư cũ.
        boolean arrived = lastSeenId >= 0 && latestId > lastSeenId;
        lastSeenId = Math.max(lastSeenId, latestId);
        if (!arrived) return;
        Snackbar.make(host.findViewById(android.R.id.content), ReviewActivity.str(latest, "title"), Snackbar.LENGTH_LONG)
                .setAction("Xem", v -> open()).show();
        onArrived.run();
    }
}
