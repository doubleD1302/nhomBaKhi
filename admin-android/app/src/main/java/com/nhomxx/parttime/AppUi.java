package com.nhomxx.parttime;

import android.view.LayoutInflater;
import android.view.View;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.TextView;

import androidx.core.graphics.Insets;
import androidx.core.view.ViewCompat;
import androidx.core.view.WindowCompat;
import androidx.core.view.WindowInsetsCompat;

import com.google.android.material.textfield.TextInputLayout;
import com.google.gson.JsonObject;

import java.text.ParseException;
import java.text.SimpleDateFormat;
import java.util.Calendar;
import java.util.Date;
import java.util.Locale;
import java.util.TimeZone;

final class AppUi {
    private AppUi() {}

    static void showScreen(ManagementActivity activity, int layout) {
        WindowCompat.setDecorFitsSystemWindows(activity.getWindow(), false);
        LinearLayout frame = new LinearLayout(activity);
        frame.setOrientation(LinearLayout.VERTICAL);
        View page = activity.getLayoutInflater().inflate(layout, frame, false);
        frame.addView(page, new LinearLayout.LayoutParams(-1, 0, 1));
        frame.addView(new TaskBar(activity), new LinearLayout.LayoutParams(-1, -2));
        activity.setContentView(frame);
        page.setAlpha(0.7f);
        page.animate().alpha(1f).setDuration(160).start();
        fitWindow(activity.findViewById(android.R.id.content));
    }

    /** Chừa chỗ cho thanh trạng thái, thanh điều hướng và bàn phím. */
    static void fitWindow(View content) {
        ViewCompat.setOnApplyWindowInsetsListener(content, (view, window) -> {
            Insets bars = window.getInsets(WindowInsetsCompat.Type.systemBars()
                    | WindowInsetsCompat.Type.displayCutout() | WindowInsetsCompat.Type.ime());
            view.setPadding(bars.left, bars.top, bars.right, bars.bottom);
            return WindowInsetsCompat.CONSUMED;
        });
        ViewCompat.requestApplyInsets(content);
    }

    static EditText addField(LinearLayout form, String hint) {
        TextInputLayout field = (TextInputLayout) LayoutInflater.from(form.getContext())
                .inflate(R.layout.dialog_field, form, false);
        field.setHint(hint);
        form.addView(field);
        return field.getEditText();
    }

    static TextInputLayout addPassword(LinearLayout form, String hint) {
        EditText input = addField(form, hint);
        input.setInputType(android.text.InputType.TYPE_CLASS_TEXT
                | android.text.InputType.TYPE_TEXT_VARIATION_PASSWORD);
        TextInputLayout field = (TextInputLayout) form.getChildAt(form.getChildCount() - 1);
        field.setEndIconMode(TextInputLayout.END_ICON_PASSWORD_TOGGLE);
        field.setEndIconContentDescription("Hiện hoặc ẩn mật khẩu");
        return field;
    }

    // API timestamps include UTC time. Shift dates on the other hand are local calendar dates.
    static String localTimestamp(String raw) {
        if (raw.isEmpty()) return raw;
        try {
            SimpleDateFormat utc = new SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss.SSS'Z'", Locale.US);
            utc.setTimeZone(TimeZone.getTimeZone("UTC"));
            Date date = utc.parse(raw);
            return date == null ? raw : new SimpleDateFormat("HH:mm  ·  dd/MM/yyyy", Locale.US).format(date);
        } catch (ParseException ignored) {
            return raw;
        }
    }

    /** Mốc thời gian của máy chủ thành giờ Việt Nam, ví dụ "08:22". */
    static String clock(String raw) {
        if (raw.isEmpty()) return "–";
        try {
            SimpleDateFormat utc = new SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss.SSS'Z'", Locale.US);
            utc.setTimeZone(TimeZone.getTimeZone("UTC"));
            SimpleDateFormat local = new SimpleDateFormat("HH:mm", Locale.US);
            local.setTimeZone(VIETNAM);
            return local.format(java.util.Objects.requireNonNull(utc.parse(raw)));
        } catch (ParseException invalid) {
            return raw;
        }
    }

    /** 3.8 thành "3,8 giờ". */
    static String hours(double value) {
        return new java.text.DecimalFormat("0.##", new java.text.DecimalFormatSymbols(new Locale("vi", "VN"))).format(value) + " giờ";
    }

    static boolean validLicense(String raw) {
        try {
            java.net.URI url=new java.net.URI(raw);
            return "https".equalsIgnoreCase(url.getScheme()) && url.getHost()!=null
                    && url.getRawUserInfo()==null && url.getPort()<=65535;
        } catch (java.net.URISyntaxException bad) { return false; }
    }

    static String shiftDate(String raw) {
        return raw.length() < 10 ? raw :
                raw.substring(8, 10) + "/" + raw.substring(5, 7) + "/" + raw.substring(0, 4);
    }

    static String shiftTime(String raw) {
        return raw.length() < 5 ? raw : raw.substring(0, 5);
    }

    private static final TimeZone VIETNAM = TimeZone.getTimeZone("Asia/Ho_Chi_Minh");

    static String isoDate(Calendar date) {
        SimpleDateFormat format = new SimpleDateFormat("yyyy-MM-dd", Locale.US);
        format.setTimeZone(VIETNAM);
        return format.format(date.getTime());
    }

    /** 2027-01-02 thành "Thứ 7, 02/01/2027". */
    static String shiftDay(String raw) {
        try {
            SimpleDateFormat format = new SimpleDateFormat("yyyy-MM-dd", Locale.US);
            format.setTimeZone(VIETNAM);
            Calendar day = Calendar.getInstance(VIETNAM);
            day.setTime(java.util.Objects.requireNonNull(format.parse(raw)));
            int weekday = day.get(Calendar.DAY_OF_WEEK);
            return (weekday == Calendar.SUNDAY ? "Chủ nhật" : "Thứ " + weekday) + ", " + shiftDate(raw);
        } catch (ParseException | NullPointerException invalid) {
            return raw;
        }
    }

    static String shiftTimes(JsonObject shift) {
        return shiftTime(ReviewActivity.str(shift, "startTime")) + " – " + shiftTime(ReviewActivity.str(shift, "endTime"));
    }

    /** 2027-01-02 thành "T7 02/01". */
    static String shortDay(String raw) {
        String full = shiftDay(raw);
        if (full.equals(raw)) return raw;
        return (full.startsWith("Chủ nhật") ? "CN" : "T" + full.charAt(4)) + " " + shiftDate(raw).substring(0, 5);
    }

    static String timeAgo(String raw) {
        try {
            SimpleDateFormat utc = new SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss.SSS'Z'", Locale.US);
            utc.setTimeZone(TimeZone.getTimeZone("UTC"));
            Date at = utc.parse(raw);
            if (at == null) return raw;
            long minutes = Math.max(0, (System.currentTimeMillis() - at.getTime()) / 60_000);
            if (minutes < 1) return "Vừa xong";
            if (minutes < 60) return minutes + " phút trước";
            if (minutes < 24 * 60) return minutes / 60 + " giờ trước";
            if (minutes < 7 * 24 * 60) return minutes / (24 * 60) + " ngày trước";
            return localTimestamp(raw);
        } catch (ParseException invalid) {
            return raw;
        }
    }

    static String statusLabel(String status) {
        return switch (status) {
            case "CHO_DUYET" -> "Chờ duyệt";
            case "DA_DUYET" -> "Đã duyệt";
            case "TU_CHOI" -> "Đã từ chối";
            case "BI_KHOA" -> "Đã khóa";
            case "DA_GO" -> "Đã gỡ";
            case "CHO_XU_LY" -> "Chờ xử lý";
            case "CONFIRMED" -> "Có vi phạm";
            case "DISMISSED" -> "Đã bác bỏ";
            case "CAN_DUYET_THU_CONG" -> "Cần kiểm tra";
            case "KHIEU_NAI" -> "Khiếu nại";
            case "SAP_TOI" -> "Sắp tới";
            case "CHUA_VAO" -> "Chưa vào ca";
            case "DANG_LAM" -> "Đang làm";
            case "THIEU_GIO_RA" -> "Quên ra ca";
            case "VANG_MAT" -> "Vắng mặt";
            case "CHO_TRA" -> "Chờ trả lương";
            case "DA_TRA" -> "Đã trả";
            case "DA_NHAN_TIEN" -> "Sinh viên đã nhận";
            default -> status.replace('_', ' ');
        };
    }

    static final String FULL = "Đủ người";

    static void showStatus(TextView badge, String status) {
        badge.setVisibility(status.isEmpty() ? View.GONE : View.VISIBLE);
        badge.setText(statusLabel(status));
        int background = R.drawable.badge_amber;
        int foreground = R.color.amber;
        switch (status) {
            case "DA_DUYET", "DISMISSED", "DANG_LAM", "DA_TRA", "DA_NHAN_TIEN", FULL -> {
                background = R.drawable.badge_teal;
                foreground = R.color.success;
            }
            case "BI_KHOA", "DA_GO", "TU_CHOI", "CONFIRMED", "VANG_MAT", "THIEU_GIO_RA", "KHIEU_NAI" -> {
                background = R.drawable.badge_rose;
                foreground = R.color.danger;
            }
        }
        badge.setBackgroundResource(background);
        badge.setTextColor(badge.getContext().getColor(foreground));
    }
}
