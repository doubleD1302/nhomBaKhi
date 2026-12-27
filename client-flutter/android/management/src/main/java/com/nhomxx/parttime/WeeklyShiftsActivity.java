package com.nhomxx.parttime;

import android.app.DatePickerDialog;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.os.Bundle;
import android.view.Gravity;
import android.view.View;
import android.widget.LinearLayout;
import android.widget.TextView;
import com.google.gson.JsonObject;
import java.text.SimpleDateFormat;
import java.util.ArrayList;
import java.util.Calendar;
import java.util.Comparator;
import java.util.List;
import java.util.Locale;
import java.util.TimeZone;

abstract class WeeklyShiftsActivity extends ReviewActivity {
    private static final String[] DAYS = {"T2","T3","T4","T5","T6","T7","CN"};
    private static final TimeZone ZONE = TimeZone.getTimeZone("Asia/Ho_Chi_Minh");
    private final Calendar monday = Calendar.getInstance(ZONE);
    private int selected = -1;
    private int accent;
    private LinearLayout header;
    private List<Slot> slots;

    static class Slot {
        final String date, start, end;
        final ReviewAdapter.ReviewRow row;

        Slot(JsonObject item, String details, String status, List<ReviewAdapter.ActionSpec> actions) {
            date = str(item, "workDate");
            start = AppUi.shiftTime(str(item, "startTime"));
            end = AppUi.shiftTime(str(item, "endTime"));
            row = new ReviewAdapter.ReviewRow(numInt(item,"id"), start + " – " + end,
                    str(item,"title") + "\n" + details, status, actions);
        }

        private int minutes(String time) {
            if (!time.matches("\\d\\d:\\d\\d")) return 0;
            return Integer.parseInt(time.substring(0,2))*60 + Integer.parseInt(time.substring(3));
        }
    }

    @Override protected void onReady(Bundle state) {
        super.onReady(state);
        accent = session.isEmployer() ? R.color.forest : R.color.brand;
        header = findViewById(R.id.weekHeader);
        if (state != null) {
            monday.setTimeInMillis(state.getLong("week", monday.getTimeInMillis()));
            selected = state.getInt("day", -1);
        }
        monday.add(Calendar.DATE, -index(monday));
    }

    @Override protected void onSaveInstanceState(Bundle state) {
        state.putLong("week", monday.getTimeInMillis());
        state.putInt("day", selected);
        super.onSaveInstanceState(state);
    }

    @Override protected void showLoading() {
        header.setVisibility(View.GONE);
        super.showLoading();
    }

    protected void showSlots(List<Slot> rows) {
        rows.sort(Comparator.comparing((Slot s) -> s.date).thenComparing(s -> s.start)
                .thenComparingInt(s -> s.row.id));
        slots = rows;
        header.setVisibility(View.VISIBLE);
        displayWeek();
    }

    private int index(Calendar day) {
        return (day.get(Calendar.DAY_OF_WEEK) + 5) % 7;
    }

    protected void focusDay(Calendar day) {
        selected = index(day);
        monday.setTimeInMillis(day.getTimeInMillis());
        monday.add(Calendar.DATE, -selected);
    }

    protected Calendar suggestedDate() {
        Calendar next = Calendar.getInstance(ZONE);
        if (selected >= 0) return dayAt(selected);
        next.add(Calendar.DATE, 1);
        return iso(monday).compareTo(iso(next)) > 0 ? dayAt(0) : next;
    }

    protected String iso(Calendar date) {
        SimpleDateFormat fmt = new SimpleDateFormat("yyyy-MM-dd", Locale.US);
        fmt.setTimeZone(ZONE);
        return fmt.format(date.getTime());
    }

    private Calendar dayAt(int offset) {
        Calendar day = (Calendar) monday.clone();
        day.add(Calendar.DATE, offset);
        return day;
    }

    private String label(Calendar date) {
        return date.get(Calendar.DATE) + "/" + (date.get(Calendar.MONTH) + 1);
    }

    private void move(int days) {
        monday.add(Calendar.DATE, days);
        selected = -1;
        displayWeek();
    }

    private int dp(int size) {
        return Math.round(size * getResources().getDisplayMetrics().density);
    }

    private LinearLayout line() {
        LinearLayout line = new LinearLayout(this);
        line.setGravity(Gravity.CENTER_VERTICAL);
        header.addView(line, -1, -2);
        return line;
    }

    private TextView text(LinearLayout parent, String value, int size, int width, Runnable action) {
        TextView view = new TextView(this);
        view.setGravity(Gravity.CENTER);
        view.setText(value);
        view.setTextSize(size);
        view.setTypeface(Typeface.DEFAULT_BOLD);
        view.setTextColor(getColor(action == null ? R.color.muted : accent));
        view.setMinHeight(dp(42));
        if (action != null) {
            view.setOnClickListener(v -> action.run());
            view.setBackgroundResource(android.R.drawable.list_selector_background);
            view.setFocusable(true);
        }
        parent.addView(view, new LinearLayout.LayoutParams(dp(width), -2, width == 0 ? 1 : 0));
        return view;
    }

    private void displayWeek() {
        header.removeAllViews();
        Calendar today = Calendar.getInstance(ZONE);
        Calendar sunday = dayAt(6);
        LinearLayout nav = line();
        text(nav,"‹",27,48,() -> move(-7)).setContentDescription("Tuần trước");
        text(nav,label(monday) + " – " + label(sunday) + "/" + sunday.get(Calendar.YEAR),16,0,() ->
            new DatePickerDialog(this, (picker,y,m,d) -> {
                monday.set(y,m,d);
                move(-index(monday));
            },monday.get(Calendar.YEAR),monday.get(Calendar.MONTH),monday.get(Calendar.DATE)).show());
        text(nav,"›",27,48,() -> move(7)).setContentDescription("Tuần sau");

        List<ReviewAdapter.ReviewRow> rows = new ArrayList<>();
        LinearLayout days = line();
        int total = 0;
        String now = iso(today);
        for (int i=0; i<7; i++) {
            final int pos = i;
            Calendar day = dayAt(i);
            String key = iso(day);
            int count = 0;
            for (Slot slot : slots) {
                if (!key.equals(slot.date)) continue;
                count++;
                if (selected != -1 && selected != i) continue;
                slot.row.dayLabel = DAYS[i] + " · " + label(day);
                slot.row.dayColor = accent;
                rows.add(slot.row);
                total += Math.max(0, slot.minutes(slot.end) - slot.minutes(slot.start));
            }

            boolean active = selected == i;
            boolean current = now.equals(key);
            TextView cell = text(days,DAYS[i] + "\n" + day.get(Calendar.DATE),14,0,() -> {
                selected = selected == pos ? -1 : pos;
                displayWeek();
            });
            cell.setSelected(active);
            cell.setContentDescription(DAYS[i] + " " + label(day) + ", " + count + " ca");
            int onAccent = session.isEmployer() ? R.color.on_forest : R.color.on_brand;
            cell.setTextColor(getColor(active ? onAccent : current ? accent : R.color.text_primary));
            cell.setPadding(0,dp(6),0,dp(6));
            LinearLayout.LayoutParams lp = (LinearLayout.LayoutParams) cell.getLayoutParams();
            lp.setMargins(dp(2),0,dp(2),0);
            GradientDrawable bg = new GradientDrawable();
            bg.setColor(getColor(active ? accent : current ?
                    (session.isEmployer() ? R.color.sage : R.color.tint) : R.color.surface));
            bg.setCornerRadius(dp(13));
            bg.setStroke(dp(1),getColor(active || current ? accent : R.color.card_border));
            cell.setBackground(bg);
            GradientDrawable dot = new GradientDrawable();
            dot.setCornerRadius(dp(3));
            dot.setSize(dp(count>1 ? 12 : 5),dp(5));
            dot.setColor(count == 0 ? 0 : getColor(active ? onAccent : accent));
            cell.setCompoundDrawablePadding(dp(4));
            cell.setCompoundDrawablesWithIntrinsicBounds(null,null,null,dot);
        }
        LinearLayout summary = line();
        String hours = total == 0 ? "" : "  ·  " + total/60 + " giờ" + (total%60 == 0 ? "" : " " + total%60 + " phút");
        text(summary, rows.size() + " ca" + hours,13,0,null).setGravity(Gravity.CENTER_VERTICAL);
        if (selected >= 0) text(summary,"Cả tuần",13,68,() -> move(0));
        text(summary,"Hôm nay",13,74,() -> { focusDay(today); displayWeek(); });
        emptyText.setText(selected == -1 ? "Tuần này chưa có ca" : "Ngày này chưa có ca");
        showRows(rows);
    }
}
