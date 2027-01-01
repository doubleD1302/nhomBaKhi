package com.nhomxx.parttime;

import android.content.Context;
import android.view.Gravity;
import android.view.View;
import android.widget.LinearLayout;
import android.widget.TextView;

import com.google.android.material.color.MaterialColors;
import com.google.gson.JsonArray;
import com.google.gson.JsonElement;
import com.google.gson.JsonObject;

import java.util.ArrayList;
import java.util.List;

/** Khung lịch gọn trên thẻ tin và thẻ ứng viên: mỗi dòng là ngày, giờ, số người đã nhận. */
final class SchedulePanel {
    private static final int PREVIEW = 6;

    private SchedulePanel() {}

    private static List<JsonObject> upcoming(JsonArray shifts) {
        List<JsonObject> upcoming = new ArrayList<>();
        for (JsonElement item : shifts) {
            JsonObject shift = item.getAsJsonObject();
            boolean past = shift.has("open") && !shift.get("open").getAsBoolean();
            if (!past) upcoming.add(shift);
        }
        return upcoming;
    }

    /** Một dòng cho thẻ: "3 ca · T7 02/01, 08:00 – 12:00". */
    static String summary(JsonArray shifts) {
        if (shifts == null) return "";
        List<JsonObject> upcoming = upcoming(shifts);
        if (upcoming.isEmpty()) return shifts.isEmpty() ? "Chưa có ca" : "Các ca đã kết thúc";
        JsonObject first = upcoming.get(0);
        return upcoming.size() + " ca  ·  " + AppUi.shortDay(ReviewActivity.str(first, "workDate")) + ", "
                + AppUi.shiftTimes(first);
    }

    /** heading ví dụ "Lịch làm" hoặc "Ca đã chọn". shifts null thì ẩn khung. */
    static void show(LinearLayout panel, String heading, JsonArray shifts) {
        panel.removeAllViews();
        panel.setVisibility(shifts == null ? View.GONE : View.VISIBLE);
        if (shifts == null) return;

        List<JsonObject> upcoming = upcoming(shifts);
        Context context = panel.getContext();
        panel.setOrientation(LinearLayout.VERTICAL);
        panel.setBackgroundResource(R.drawable.schedule_panel);
        panel.setPadding(dp(context, 12), dp(context, 11), dp(context, 12), dp(context, 12));
        String summary = !upcoming.isEmpty() ? upcoming.size() + " ca"
                : shifts.isEmpty() ? "chưa có ca" : "các ca đã kết thúc";
        TextView title = JobEditor.label(context, heading + "  ·  " + summary, 13);
        title.setTypeface(android.graphics.Typeface.DEFAULT_BOLD);
        panel.addView(title);

        for (JsonObject shift : upcoming.subList(0, Math.min(PREVIEW, upcoming.size()))) panel.addView(row(context, shift));
        if (upcoming.size() > PREVIEW) {
            TextView more = JobEditor.label(context, "và " + (upcoming.size() - PREVIEW) + " ca khác", 13);
            more.setPadding(0, dp(context, 7), 0, 0);
            panel.addView(more);
        }
    }

    private static View row(Context context, JsonObject shift) {
        LinearLayout row = new LinearLayout(context);
        row.setGravity(Gravity.CENTER_VERTICAL);
        row.setPadding(0, dp(context, 7), 0, 0);

        TextView day = JobEditor.label(context, AppUi.shortDay(ReviewActivity.str(shift, "workDate")), 14);
        day.setTypeface(android.graphics.Typeface.DEFAULT_BOLD);
        day.setTextColor(MaterialColors.getColor(context, androidx.appcompat.R.attr.colorPrimary, 0));
        row.addView(day, dp(context, 76), -2);

        TextView time = JobEditor.label(context, AppUi.shiftTimes(shift), 14);
        time.setTextColor(context.getColor(R.color.text_primary));
        row.addView(time, new LinearLayout.LayoutParams(0, -2, 1));

        int needed = ReviewActivity.numInt(shift, "neededWorkers");
        row.addView(JobEditor.label(context, shift.has("claimedWorkers")
                ? ReviewActivity.numInt(shift, "claimedWorkers") + "/" + needed : needed + " người", 13));
        return row;
    }

    private static int dp(Context context, int value) {
        return Math.round(context.getResources().getDisplayMetrics().density * value);
    }
}
