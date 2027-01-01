package com.nhomxx.parttime;

import com.google.android.material.datepicker.MaterialDatePicker;
import com.google.android.material.timepicker.MaterialTimePicker;
import com.google.android.material.timepicker.TimeFormat;

import java.util.Calendar;
import java.util.Locale;
import java.util.TimeZone;
import java.util.function.Consumer;

/** Lịch và đồng hồ chọn giờ theo đúng màu của ứng dụng. */
final class Pickers {
    private Pickers() {}

    static void date(ManagementActivity host, Calendar current, Consumer<Calendar> onPick) {
        // MaterialDatePicker làm việc với mốc 0 giờ UTC của ngày được chọn.
        Calendar utc = Calendar.getInstance(TimeZone.getTimeZone("UTC"));
        utc.clear();
        utc.set(current.get(Calendar.YEAR), current.get(Calendar.MONTH), current.get(Calendar.DATE));
        MaterialDatePicker<Long> picker = MaterialDatePicker.Builder.datePicker().setTitleText("Chọn ngày")
                .setSelection(utc.getTimeInMillis()).setPositiveButtonText("Chọn").setNegativeButtonText("Đóng").build();
        picker.addOnPositiveButtonClickListener(millis -> {
            utc.setTimeInMillis(millis);
            Calendar picked = (Calendar) current.clone();
            picked.set(utc.get(Calendar.YEAR), utc.get(Calendar.MONTH), utc.get(Calendar.DATE));
            onPick.accept(picked);
        });
        picker.show(host.getSupportFragmentManager(), "date");
    }

    /** current và kết quả có dạng "08:30". */
    static void time(ManagementActivity host, String title, String current, Consumer<String> onPick) {
        MaterialTimePicker picker = new MaterialTimePicker.Builder().setTimeFormat(TimeFormat.CLOCK_24H)
                .setHour(Integer.parseInt(current.substring(0, 2))).setMinute(Integer.parseInt(current.substring(3, 5)))
                .setTitleText(title).setPositiveButtonText("Chọn").setNegativeButtonText("Đóng").build();
        picker.addOnPositiveButtonClickListener(v ->
                onPick.accept(String.format(Locale.US, "%02d:%02d", picker.getHour(), picker.getMinute())));
        picker.show(host.getSupportFragmentManager(), "time");
    }
}
