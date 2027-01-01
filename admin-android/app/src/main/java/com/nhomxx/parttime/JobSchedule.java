package com.nhomxx.parttime;

import android.view.Gravity;
import android.view.View;
import android.widget.LinearLayout;
import android.widget.TextView;

import com.google.android.material.button.MaterialButton;
import com.google.gson.JsonArray;
import com.google.gson.JsonObject;

import java.util.ArrayList;
import java.util.Calendar;
import java.util.Comparator;
import java.util.List;
import java.util.TimeZone;
import java.util.function.IntSupplier;

/** Bước "Lịch làm" khi đăng tin: thêm, bớt ca. Chưa có ca thì chưa đi tiếp được. */
final class JobSchedule {
    private static final int MAX_SHIFTS = 30;

    private final ManagementActivity host;
    private final LinearLayout list;
    private final TextView total;
    private final List<JsonObject> shifts = new ArrayList<>();

    JobSchedule(ManagementActivity host, LinearLayout panel, IntSupplier defaultWorkers) {
        this.host = host;
        total = JobEditor.label(host, "", 14);
        panel.addView(total, -1, -2);
        list = new LinearLayout(host);
        list.setOrientation(LinearLayout.VERTICAL);
        panel.addView(list, -1, -2);
        MaterialButton add = JobEditor.button(host, "＋  Thêm ca làm", false);
        add.setBackgroundTintList(android.content.res.ColorStateList.valueOf(host.getColor(R.color.sage)));
        add.setOnClickListener(v -> ShiftForm.show(host, suggestedDay(), null, defaultWorkers.getAsInt(), true,
                (day, added, sheet) -> {
                    if (add(added)) sheet.dismiss();
                }));
        LinearLayout.LayoutParams params = new LinearLayout.LayoutParams(-1, dp(54));
        params.topMargin = dp(10);
        panel.addView(add, params);
        render();
    }

    boolean isEmpty() { return shifts.isEmpty(); }

    JsonArray toJson() {
        JsonArray array = new JsonArray();
        for (JsonObject shift : shifts) array.add(shift);
        return array;
    }

    private int dp(int value) { return Math.round(host.getResources().getDisplayMetrics().density * value); }

    /** Ngày sau ca cuối cùng đã thêm, hoặc ngày mai khi chưa có ca nào. */
    private Calendar suggestedDay() {
        Calendar day = Calendar.getInstance(TimeZone.getTimeZone("Asia/Ho_Chi_Minh"));
        if (!shifts.isEmpty()) {
            String[] last = ReviewActivity.str(shifts.get(shifts.size() - 1), "workDate").split("-");
            day.set(Integer.parseInt(last[0]), Integer.parseInt(last[1]) - 1, Integer.parseInt(last[2]));
        }
        day.add(Calendar.DATE, 1);
        return day;
    }

    private static String key(JsonObject shift) {
        return ReviewActivity.str(shift, "workDate") + ReviewActivity.str(shift, "startTime")
                + ReviewActivity.str(shift, "endTime");
    }

    private boolean add(List<JsonObject> added) {
        if (shifts.size() + added.size() > MAX_SHIFTS) {
            host.toast("Mỗi tin tối đa " + MAX_SHIFTS + " ca");
            return false;
        }
        for (JsonObject shift : added) {
            for (JsonObject old : shifts) {
                if (key(old).equals(key(shift))) {
                    host.toast("Lịch đã có ca " + AppUi.shiftDay(ReviewActivity.str(shift, "workDate")) + " giờ này");
                    return false;
                }
            }
        }
        shifts.addAll(added);
        shifts.sort(Comparator.comparing(JobSchedule::key));
        render();
        return true;
    }

    private void render() {
        list.removeAllViews();
        total.setText(shifts.isEmpty()
                ? "Sinh viên xem lịch rồi mới ứng tuyển, nên tin cần ít nhất một ca."
                : shifts.size() + " ca. Sinh viên sẽ chọn ca ngay khi ứng tuyển.");
        if (shifts.isEmpty()) list.addView(emptyState());
        for (JsonObject shift : shifts) list.addView(row(shift));
    }

    private View emptyState() {
        TextView empty = JobEditor.label(host, "Chưa có ca nào", 16);
        empty.setGravity(Gravity.CENTER);
        empty.setBackgroundResource(R.drawable.surface_card);
        empty.setPadding(dp(16), dp(28), dp(16), dp(28));
        empty.setCompoundDrawablePadding(dp(12));
        android.graphics.drawable.Drawable icon = host.getDrawable(R.drawable.ic_emp_shifts);
        icon.setBounds(0, 0, dp(44), dp(44));
        empty.setCompoundDrawables(null, icon, null, null);
        LinearLayout.LayoutParams params = new LinearLayout.LayoutParams(-1, -2);
        params.topMargin = dp(12);
        empty.setLayoutParams(params);
        return empty;
    }

    private View row(JsonObject shift) {
        LinearLayout row = new LinearLayout(host);
        row.setGravity(Gravity.CENTER_VERTICAL);
        row.setBackgroundResource(R.drawable.surface_card);
        row.setPadding(dp(16), dp(10), dp(6), dp(10));
        LinearLayout.LayoutParams params = new LinearLayout.LayoutParams(-1, -2);
        params.topMargin = dp(8);
        row.setLayoutParams(params);

        LinearLayout text = new LinearLayout(host);
        text.setOrientation(LinearLayout.VERTICAL);
        text.addView(JobEditor.label(host, AppUi.shiftTimes(shift), 17));
        text.addView(JobEditor.label(host, AppUi.shiftDay(ReviewActivity.str(shift, "workDate")) + "  ·  "
                + ReviewActivity.numInt(shift, "neededWorkers") + " người", 14));
        row.addView(text, new LinearLayout.LayoutParams(0, -2, 1));

        MaterialButton remove = JobEditor.button(host, "Bỏ", false);
        remove.setTextColor(host.getColor(R.color.danger));
        remove.setMinWidth(0);
        remove.setMinimumWidth(0);
        remove.setContentDescription("Bỏ ca " + AppUi.shiftTimes(shift));
        remove.setOnClickListener(v -> {
            shifts.remove(shift);
            render();
        });
        row.addView(remove, dp(64), dp(48));
        return row;
    }
}
