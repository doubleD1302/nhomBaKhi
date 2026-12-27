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

import java.text.ParseException;
import java.text.SimpleDateFormat;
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
        View content = activity.findViewById(android.R.id.content);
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

    static String statusLabel(String status) {
        return switch (status) {
            case "CHO_DUYET" -> "Chờ duyệt";
            case "DA_DUYET" -> "Đã duyệt";
            case "TU_CHOI" -> "Đã từ chối";
            case "BI_KHOA" -> "Đã khóa";
            case "DA_GO" -> "Đã gỡ";
            case "CHO_XU_LY" -> "Chờ xử lý";
            case "CONFIRMED" -> "Đã xác nhận vi phạm";
            case "DISMISSED" -> "Đã bác bỏ";
            case "CAN_DUYET_THU_CONG" -> "Cần duyệt thủ công";
            default -> status.replace('_', ' ');
        };
    }

    static void showStatus(TextView badge, String status) {
        badge.setVisibility(status.isEmpty() ? View.GONE : View.VISIBLE);
        badge.setText(statusLabel(status));
        int background = R.drawable.badge_amber;
        int foreground = R.color.amber;
        switch (status) {
            case "DA_DUYET", "DISMISSED" -> {
                background = R.drawable.badge_teal;
                foreground = R.color.success;
            }
            case "BI_KHOA", "DA_GO", "TU_CHOI", "CONFIRMED" -> {
                background = R.drawable.badge_rose;
                foreground = R.color.danger;
            }
        }
        badge.setBackgroundResource(background);
        badge.setTextColor(badge.getContext().getColor(foreground));
    }
}
