package com.nhomxx.parttime;

import android.content.Intent;
import android.content.res.ColorStateList;
import android.graphics.Typeface;
import android.util.TypedValue;
import android.view.Gravity;
import android.view.View;
import android.widget.ImageView;
import android.widget.LinearLayout;
import android.widget.TextView;

import androidx.core.widget.TextViewCompat;

/** One dashboard owns the Flutter result. At most one secondary tab sits above it. */
final class TaskBar extends LinearLayout {
    private final ManagementActivity owner;

    TaskBar(ManagementActivity activity) {
        super(activity);
        owner = activity;
        setOrientation(VERTICAL);
        setBackgroundColor(activity.getColor(R.color.surface));
        View line = new View(activity);
        line.setBackgroundColor(activity.getColor(R.color.card_border));
        addView(line, new LayoutParams(-1, dp(1)));
        LinearLayout row = new LinearLayout(activity);
        row.setBaselineAligned(false);
        addView(row, new LayoutParams(-1, -2));
        tab(row, "Trang chủ", R.drawable.nav_home, DashboardActivity.class);
        if (activity.session.isEmployer()) {
            tab(row, "Tin đăng", R.drawable.nav_jobs, EmployerJobsActivity.class);
            tab(row, "Ứng viên", R.drawable.nav_people, EmployerApplicationsActivity.class);
            tab(row, "Ca làm", R.drawable.nav_calendar, EmployerShiftsActivity.class);
            tab(row, "Công ty", R.drawable.nav_company, EmployerProfileActivity.class);
        } else {
            tab(row, "Công ty", R.drawable.nav_company, EmployersActivity.class);
            tab(row, "Tin đăng", R.drawable.nav_jobs, JobsActivity.class);
            tab(row, "Ca làm", R.drawable.nav_calendar, AdminShiftsActivity.class);
            tab(row, "Thống kê", R.drawable.nav_chart, AnalyticsActivity.class);
        }
    }

    private int dp(int value) {
        return Math.round(getResources().getDisplayMetrics().density * value);
    }

    private void tab(LinearLayout row, String title, int icon, Class<? extends ManagementActivity> target) {
        boolean active = target.isInstance(owner);
        int accent = owner.getColor(owner.session.isEmployer() ? R.color.forest : R.color.brand);
        int color = active ? accent : owner.getColor(R.color.muted);
        LinearLayout item = new LinearLayout(owner);
        item.setOrientation(VERTICAL);
        item.setGravity(Gravity.CENTER_HORIZONTAL);
        item.setSelected(active);
        item.setFocusable(true);
        item.setContentDescription(title);
        TypedValue ripple = new TypedValue();
        owner.getTheme().resolveAttribute(android.R.attr.selectableItemBackground, ripple, true);
        item.setBackgroundResource(ripple.resourceId);
        View indicator = new View(owner);
        if (active) indicator.setBackgroundColor(accent);
        item.addView(indicator, new LayoutParams(dp(32), dp(3)));
        ImageView image = new ImageView(owner);
        image.setImageResource(icon);
        image.setImageTintList(ColorStateList.valueOf(color));
        LayoutParams size = new LayoutParams(dp(24), dp(24));
        size.topMargin = dp(9);
        item.addView(image, size);
        TextView label = new TextView(owner);
        label.setGravity(Gravity.CENTER);
        label.setText(title);
        label.setMaxLines(1);
        label.setIncludeFontPadding(false);
        label.setTypeface(Typeface.create("sans-serif-medium", active ? Typeface.BOLD : Typeface.NORMAL));
        label.setTextColor(color);
        label.setTextSize(12);
        TextViewCompat.setAutoSizeTextTypeUniformWithConfiguration(label, 9, 12, 1, TypedValue.COMPLEX_UNIT_SP);
        LayoutParams text = new LayoutParams(-1, dp(19));
        text.topMargin = dp(3);
        item.addView(label, text);
        item.setPadding(dp(1), 0, dp(1), dp(8));
        item.setOnClickListener(v -> {
            if (active || owner.isFinishing() || owner.session != Session.current()) return;
            Runnable navigate = () -> {
                if (target != DashboardActivity.class) {
                    owner.startActivity(new Intent(owner, target).addFlags(Intent.FLAG_ACTIVITY_NO_ANIMATION));
                }
                if (!(owner instanceof DashboardActivity)) owner.finish();
            };
            if (owner instanceof EmployerProfileActivity profile) profile.beforeLeaving(navigate);
            else if (owner instanceof EmployerJobsActivity jobs) jobs.beforeLeaving(navigate);
            else navigate.run();
        });
        row.addView(item, new LayoutParams(0, -2, 1));
    }
}
