package com.nhomxx.parttime;

import android.text.InputType;
import android.view.Gravity;
import android.view.View;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.TextView;


import com.google.android.material.color.MaterialColors;
import com.google.gson.JsonObject;

import java.util.ArrayList;
import java.util.Calendar;
import java.util.List;

/**
 * Bảng nhập ca làm, dùng chung cho lúc đăng tin và lúc mở thêm ca.
 * Mỗi ca trả về là JSON đúng dạng máy chủ cần: workDate, startTime, endTime, neededWorkers.
 */
final class ShiftForm {
    /** day là ngày đã chọn. Người gọi tự đóng bảng, để giữ lại nội dung khi máy chủ báo lỗi. */
    interface Done { void accept(Calendar day, List<JsonObject> shifts, Sheet sheet); }

    private static final String[][] PRESETS = {
            {"Sáng", "08:00", "12:00"}, {"Chiều", "13:00", "17:00"}, {"Tối", "18:00", "22:00"}};
    private static final int MAX_WEEKS = 8;

    private final ManagementActivity host;
    private Calendar day;
    private final LinearLayout box;
    private LinearLayout presetRow;
    private EditText date, start, end, workers, weeks;

    private ShiftForm(ManagementActivity host, Calendar day) {
        this.host = host;
        this.day = day;
        box = new LinearLayout(host);
        box.setOrientation(LinearLayout.VERTICAL);
    }

    /** header là phần thêm phía trên (ví dụ ô chọn tin), có thể null. repeat cho phép lặp hằng tuần. */
    static void show(ManagementActivity host, Calendar day, View header, int defaultWorkers,
                     boolean repeat, Done done) {
        ShiftForm form = new ShiftForm(host, day);
        if (header != null) form.box.addView(header, -1, -2);
        form.addFields(defaultWorkers, repeat);
        form.open(done);
    }

    private void addFields(int defaultWorkers, boolean repeat) {
        date = AppUi.addField(box, "Ngày làm");
        date.setText(AppUi.shiftDay(AppUi.isoDate(day)));
        date.setFocusable(false);
        date.setOnClickListener(v -> Pickers.date(host, day, picked -> {
            day = picked;
            date.setText(AppUi.shiftDay(AppUi.isoDate(day)));
        }));

        addPresets();
        LinearLayout[] times = twoColumns();
        start = timeField(times[0], "Bắt đầu", PRESETS[0][1]);
        end = timeField(times[1], "Kết thúc", PRESETS[0][2]);
        LinearLayout[] counts = repeat ? twoColumns() : new LinearLayout[]{box};
        workers = numberField(counts[0], "Số người", Math.max(1, defaultWorkers));
        if (repeat) weeks = numberField(counts[1], "Lặp (tuần)", 1);
    }

    /** Ba khung giờ hay dùng. Bấm là điền sẵn giờ, vẫn chỉnh lại được. */
    private void addPresets() {
        presetRow = new LinearLayout(host);
        for (String[] preset : PRESETS) {
            TextView chip = JobEditor.label(host, preset[0], 14);
            chip.setTypeface(android.graphics.Typeface.DEFAULT_BOLD);
            chip.setGravity(Gravity.CENTER);
            chip.setBackgroundResource(R.drawable.preset_chip);
            chip.setOnClickListener(v -> {
                start.setText(preset[1]);
                end.setText(preset[2]);
                selectPreset(chip);
            });
            LinearLayout.LayoutParams params = new LinearLayout.LayoutParams(0, dp(38), 1);
            if (presetRow.getChildCount() > 0) params.setMarginStart(dp(8));
            presetRow.addView(chip, params);
        }
        selectPreset(presetRow.getChildAt(0));
        LinearLayout.LayoutParams params = new LinearLayout.LayoutParams(-1, -2);
        params.topMargin = dp(14);
        box.addView(presetRow, params);
    }

    private void selectPreset(View picked) {
        for (int i = 0; i < presetRow.getChildCount(); i++) {
            TextView chip = (TextView) presetRow.getChildAt(i);
            chip.setSelected(chip == picked);
            chip.setTextColor(MaterialColors.getColor(chip, chip == picked
                    ? com.google.android.material.R.attr.colorOnPrimary : androidx.appcompat.R.attr.colorPrimary));
        }
    }

    private LinearLayout[] twoColumns() {
        LinearLayout row = new LinearLayout(host);
        LinearLayout[] columns = {new LinearLayout(host), new LinearLayout(host)};
        for (LinearLayout column : columns) {
            column.setOrientation(LinearLayout.VERTICAL);
            LinearLayout.LayoutParams params = new LinearLayout.LayoutParams(0, -2, 1);
            if (row.getChildCount() > 0) params.setMarginStart(dp(10));
            row.addView(column, params);
        }
        box.addView(row, -1, -2);
        return columns;
    }

    private int dp(int value) { return Math.round(host.getResources().getDisplayMetrics().density * value); }

    private EditText numberField(LinearLayout parent, String label, int value) {
        EditText field = AppUi.addField(parent, label);
        field.setInputType(InputType.TYPE_CLASS_NUMBER);
        field.setText(String.valueOf(value));
        return field;
    }

    private EditText timeField(LinearLayout parent, String label, String value) {
        EditText field = AppUi.addField(parent, label);
        field.setText(value);
        field.setFocusable(false);
        field.setOnClickListener(v -> Pickers.time(host, label, text(field), time -> {
            field.setText(time);
            end.setError(null);
            selectPreset(null);
        }));
        return field;
    }

    private void open(Done done) {
        Sheet sheet = new Sheet(host, "Thêm ca làm").add(box, 2);
        sheet.button("Thêm ca", false, () -> {
            if (valid()) done.accept(day, build(), sheet);
            return false;
        }).show();
    }

    private boolean valid() {
        if (text(start).compareTo(text(end)) >= 0) {
            end.setError("Giờ kết thúc phải sau giờ bắt đầu");
            host.toast("Giờ kết thúc phải sau giờ bắt đầu");
            return false;
        }
        Calendar finish = (Calendar) day.clone();
        finish.set(Calendar.HOUR_OF_DAY, Integer.parseInt(text(end).substring(0, 2)));
        finish.set(Calendar.MINUTE, Integer.parseInt(text(end).substring(3)));
        if (finish.getTimeInMillis() <= System.currentTimeMillis()) {
            host.toast("Chọn một ca chưa kết thúc");
            return false;
        }
        if (number(workers) < 1) {
            workers.setError("Ít nhất 1 người");
            return false;
        }
        if (weeks != null && (number(weeks) < 1 || number(weeks) > MAX_WEEKS)) {
            weeks.setError("Từ 1 đến " + MAX_WEEKS + " tuần");
            return false;
        }
        return true;
    }

    private List<JsonObject> build() {
        List<JsonObject> shifts = new ArrayList<>();
        Calendar next = (Calendar) day.clone();
        for (int week = 0; week < (weeks == null ? 1 : number(weeks)); week++) {
            JsonObject shift = new JsonObject();
            shift.addProperty("workDate", AppUi.isoDate(next));
            shift.addProperty("startTime", text(start));
            shift.addProperty("endTime", text(end));
            shift.addProperty("neededWorkers", number(workers));
            shifts.add(shift);
            next.add(Calendar.DATE, 7);
        }
        return shifts;
    }

    private static String text(EditText field) { return field.getText().toString().trim(); }

    private static int number(EditText field) {
        try { return Integer.parseInt(text(field)); } catch (NumberFormatException invalid) { return 0; }
    }
}
