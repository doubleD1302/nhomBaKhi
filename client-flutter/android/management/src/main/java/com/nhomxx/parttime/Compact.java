package com.nhomxx.parttime;

import android.content.Context;
import android.content.res.Configuration;

/** Thu nhỏ đều cả ứng dụng, gồm phần Flutter. Đổi một số SCALE là đổi cỡ chữ, khoảng cách và nút ở mọi màn hình. */
public final class Compact {
    private static final float SCALE = .9f;

    private Compact() {}

    public static Context wrap(Context base) {
        Configuration config = new Configuration(base.getResources().getConfiguration());
        config.densityDpi = Math.round(config.densityDpi * SCALE);
        return base.createConfigurationContext(config);
    }
}
