package com.nhomxx.parttime;

import android.content.Context;
import android.graphics.Typeface;
import android.util.AttributeSet;
import android.view.Gravity;
import android.widget.LinearLayout;
import android.widget.TextView;

import com.google.android.material.progressindicator.LinearProgressIndicator;

import java.util.List;

/** The page scrolls vertically. Each category has a wrapping label and an exact count. */
public class CategoryChartView extends LinearLayout {
    public static class BarEntry {
        final String label;
        final int jobCount;

        public BarEntry(String label, int jobCount) {
            this.label = label;
            this.jobCount = jobCount;
        }
    }

    public CategoryChartView(Context context, AttributeSet attrs) {
        super(context, attrs);
        setOrientation(VERTICAL);
    }

    private int dp(int value) {
        return Math.round(value * getResources().getDisplayMetrics().density);
    }

    private TextView text(String value, int color, boolean bold) {
        TextView label = new TextView(getContext());
        label.setText(value);
        label.setTextSize(13.5f);
        label.setTextColor(getContext().getColor(color));
        label.setTypeface(Typeface.create("sans-serif-medium", bold ? Typeface.BOLD : Typeface.NORMAL));
        return label;
    }

    public void setEntries(List<BarEntry> entries) {
        removeAllViews();
        if (entries == null || entries.isEmpty()) return;
        int max = 1;
        for (BarEntry entry : entries) max = Math.max(max, entry.jobCount);
        for (BarEntry entry : entries) {
            LinearLayout line = new LinearLayout(getContext());
            line.setGravity(Gravity.CENTER_VERTICAL);
            line.setPadding(0, getChildCount() == 0 ? 0 : dp(14), 0, dp(6));
            line.addView(text(entry.label, R.color.text_primary, true), new LayoutParams(0, -2, 1));
            TextView count = text(entry.jobCount + " tin", entry.jobCount > 0 ? R.color.brand : R.color.muted, true);
            count.setBackgroundResource(R.drawable.soft_pill);
            count.setPadding(dp(10), dp(3), dp(10), dp(3));
            count.setTextSize(12);
            LayoutParams countParams = new LayoutParams(-2, -2);
            countParams.setMarginStart(dp(8));
            line.addView(count, countParams);
            addView(line, new LayoutParams(-1, -2));

            LinearProgressIndicator bar = new LinearProgressIndicator(getContext());
            bar.setIndeterminate(false);
            bar.setTrackThickness(dp(8));
            bar.setTrackCornerRadius(dp(4));
            bar.setTrackColor(getContext().getColor(R.color.tint));
            bar.setIndicatorColor(getContext().getColor(R.color.brand));
            bar.setMax(max);
            bar.setProgressCompat(entry.jobCount, false);
            bar.setImportantForAccessibility(IMPORTANT_FOR_ACCESSIBILITY_NO);
            addView(bar, new LayoutParams(-1, dp(8)));
        }
    }
}
