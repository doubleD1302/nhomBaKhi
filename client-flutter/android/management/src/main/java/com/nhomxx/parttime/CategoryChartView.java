package com.nhomxx.parttime;

import android.content.Context;
import android.graphics.Canvas;
import android.graphics.Paint;
import android.graphics.RectF;
import android.util.AttributeSet;
import android.view.View;

import androidx.annotation.NonNull;
import androidx.annotation.Nullable;

import java.util.ArrayList;
import java.util.List;

public class CategoryChartView extends View {

    public static class BarEntry {
        public final String label;
        public final int jobCount;

        public BarEntry(String label, int jobCount) {
            this.label = label;
            this.jobCount = jobCount;
        }
    }

    private final List<BarEntry> entries = new ArrayList<>();
    private final Paint barPaint = new Paint(Paint.ANTI_ALIAS_FLAG);
    private final Paint gridPaint = new Paint(Paint.ANTI_ALIAS_FLAG);
    private final Paint labelPaint = new Paint(Paint.ANTI_ALIAS_FLAG);
    private final Paint valuePaint = new Paint(Paint.ANTI_ALIAS_FLAG);
    private final RectF barRect = new RectF();

    public CategoryChartView(Context context) {
        super(context);
        init(context);
    }

    public CategoryChartView(Context context, @Nullable AttributeSet attrs) {
        super(context, attrs);
        init(context);
    }

    public CategoryChartView(Context context, @Nullable AttributeSet attrs, int defStyleAttr) {
        super(context, attrs, defStyleAttr);
        init(context);
    }

    private void init(Context context) {
        float density = context.getResources().getDisplayMetrics().density;
        barPaint.setColor(context.getColor(R.color.brand));
        gridPaint.setColor(context.getColor(R.color.card_border));
        gridPaint.setStrokeWidth(density);
        labelPaint.setColor(context.getColor(R.color.muted));
        labelPaint.setTextSize(11 * density);
        labelPaint.setTextAlign(Paint.Align.CENTER);
        valuePaint.setColor(context.getColor(R.color.text_primary));
        valuePaint.setTextSize(12 * density);
        valuePaint.setFakeBoldText(true);
        valuePaint.setTextAlign(Paint.Align.CENTER);
    }

    public void setEntries(List<BarEntry> nextEntries) {
        entries.clear();
        if (nextEntries != null) {
            entries.addAll(nextEntries);
        }
        StringBuilder descriptions = new StringBuilder();
        for (BarEntry entry : entries) {
            descriptions.append(entry.label).append(", ").append(entry.jobCount).append(" tin. ");
        }
        setContentDescription(descriptions.toString());
        requestLayout();
        invalidate();
    }

    @Override
    protected void onMeasure(int widthMeasureSpec, int heightMeasureSpec) {
        int desiredWidth = (int) ((entries.size() * 84 + 32) * getResources().getDisplayMetrics().density)
                + getPaddingLeft() + getPaddingRight();
        int mode = MeasureSpec.getMode(widthMeasureSpec);
        int size = MeasureSpec.getSize(widthMeasureSpec);
        int width = mode == MeasureSpec.EXACTLY ? size : Math.max(size, desiredWidth);
        super.onMeasure(MeasureSpec.makeMeasureSpec(width, MeasureSpec.EXACTLY), heightMeasureSpec);
    }

    @Override
    protected void onDraw(@NonNull Canvas canvas) {
        super.onDraw(canvas);
        float density = getResources().getDisplayMetrics().density;
        float width = getWidth();
        float height = getHeight();

        if (entries.isEmpty()) {
            labelPaint.setTextSize(14 * density);
            canvas.drawText("Chưa có dữ liệu thống kê", width / 2f, height / 2f, labelPaint);
            labelPaint.setTextSize(11 * density);
            return;
        }

        int maxVal = 1;
        for (BarEntry e : entries) {
            if (e.jobCount > maxVal) {
                maxVal = e.jobCount;
            }
        }

        float topPad = getPaddingTop() + 28 * density;
        float bottomPad = getPaddingBottom() + 42 * density;
        float sidePad = getPaddingLeft() + 16 * density;
        float chartBottom = height - bottomPad;
        float chartHeight = Math.max(1f, chartBottom - topPad);

        for (int i = 0; i <= 3; i++) {
            float y = topPad + (chartHeight * i) / 3f;
            canvas.drawLine(sidePad, y, width - sidePad, y, gridPaint);
        }

        int count = entries.size();
        float slotWidth = (width - sidePad * 2f) / count;
        float barWidth = Math.min(48 * density, slotWidth * 0.56f);
        float radius = 8 * density;

        for (int i = 0; i < count; i++) {
            BarEntry entry = entries.get(i);
            float centerX = sidePad + slotWidth * (i + 0.5f);
            float ratio = entry.jobCount / (float) maxVal;
            float barTop = chartBottom - ratio * chartHeight;
            barRect.set(centerX - barWidth / 2f, barTop, centerX + barWidth / 2f, chartBottom);
            barPaint.setColor(getContext().getColor(entry.jobCount == maxVal ? R.color.brand : R.color.tint));
            canvas.drawRoundRect(barRect, radius, radius, barPaint);

            canvas.drawText(String.valueOf(entry.jobCount), centerX, barTop - 6 * density, valuePaint);

            String label = entry.label.length() > 10
                    ? entry.label.substring(0, 9) + "…"
                    : entry.label;
            canvas.drawText(label, centerX, chartBottom + 20 * density, labelPaint);
        }
    }
}
