package com.nhomxx.parttime;

import android.graphics.Typeface;
import android.view.Gravity;
import android.view.View;
import android.widget.LinearLayout;
import android.widget.TextView;

import com.google.android.material.color.MaterialColors;

/** Thẻ tổng kết ở đầu màn hình: một dòng chú thích, một con số lớn và vài con số nhỏ bên dưới. */
final class SummaryCard {
    private SummaryCard() {}

    /** facts gồm các cặp {số, nhãn}. */
    static void show(LinearLayout card, String caption, String headline, String[][] facts) {
        ManagementActivity host = (ManagementActivity) card.getContext();
        card.removeAllViews();
        card.setVisibility(View.VISIBLE);
        card.setBackgroundResource(R.drawable.surface_card);
        card.setPadding(dp(card, 16), dp(card, 13), dp(card, 16), dp(card, 13));
        ((LinearLayout.LayoutParams) card.getLayoutParams()).bottomMargin = dp(card, 12);

        card.addView(JobEditor.label(host, caption, 13));
        TextView number = JobEditor.label(host, headline, 23);
        number.setLetterSpacing(-.02f);
        number.setTextColor(MaterialColors.getColor(card, androidx.appcompat.R.attr.colorPrimary));
        card.addView(number);

        LinearLayout line = new LinearLayout(host);
        line.setPadding(0, dp(card, 10), 0, 0);
        for (String[] fact : facts) {
            LinearLayout cell = new LinearLayout(host);
            cell.setOrientation(LinearLayout.VERTICAL);
            TextView value = JobEditor.label(host, fact[0], 15);
            value.setTypeface(Typeface.DEFAULT_BOLD);
            value.setTextColor(host.getColor(R.color.text_primary));
            value.setSingleLine();
            cell.addView(value);
            cell.addView(JobEditor.label(host, fact[1], 12));
            line.addView(cell, new LinearLayout.LayoutParams(0, -2, 1));
        }
        line.setGravity(Gravity.TOP);
        card.addView(line, -1, -2);
    }

    private static int dp(View view, int value) {
        return Math.round(view.getResources().getDisplayMetrics().density * value);
    }
}
