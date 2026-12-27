package com.nhomxx.parttime;

import android.animation.ValueAnimator;
import android.content.Context;
import android.graphics.Canvas;
import android.graphics.Paint;
import android.util.AttributeSet;
import android.view.View;
import android.view.animation.AccelerateDecelerateInterpolator;

/** Lightweight placeholder for a review list. No animation off screen. */
public final class LoadingRows extends View {
    private final Paint brush = new Paint(Paint.ANTI_ALIAS_FLAG);
    private final ValueAnimator pulse = ValueAnimator.ofFloat(.48f,1f);
    private float level = .72f;

    public LoadingRows(Context context, AttributeSet attrs) {
        super(context,attrs);
        setContentDescription("Đang tải danh sách");
        pulse.setDuration(800);
        pulse.setInterpolator(new AccelerateDecelerateInterpolator());
        pulse.setRepeatCount(ValueAnimator.INFINITE);
        pulse.setRepeatMode(ValueAnimator.REVERSE);
        pulse.addUpdateListener(a -> {level=(float)a.getAnimatedValue();invalidate();});
    }

    @Override public void onVisibilityAggregated(boolean shown) {
        super.onVisibilityAggregated(shown);
        if (!shown) pulse.cancel();
        else if (!pulse.isStarted() && (android.os.Build.VERSION.SDK_INT<26 ||
                ValueAnimator.areAnimatorsEnabled())) pulse.start();
    }

    @Override protected void onDetachedFromWindow() {
        pulse.cancel();
        super.onDetachedFromWindow();
    }

    @Override protected void onDraw(Canvas canvas) {
        float scale=getResources().getDisplayMetrics().density;
        canvas.scale(scale,scale);
        float width=getWidth()/scale;
        for (int y=12;y<getHeight()/scale;y+=122) {
            brush.setColor(getContext().getColor(R.color.surface));
            canvas.drawRoundRect(0,y,width,y+110,16,16,brush);
            brush.setColor(getContext().getColor(R.color.card_border));
            brush.setAlpha((int)(level*248));
            canvas.drawRoundRect(16,y+17,92,y+35,8,8,brush);
            canvas.drawRoundRect(16,y+49,width*.77f,y+63,6,6,brush);
            canvas.drawRoundRect(16,y+78,width*.52f,y+88,5,5,brush);
        }
    }
}
