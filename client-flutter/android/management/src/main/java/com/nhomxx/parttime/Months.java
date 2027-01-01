package com.nhomxx.parttime;

import java.util.Calendar;
import java.util.Locale;
import java.util.TimeZone;

/** Danh sách tháng cho bộ lọc kỳ lương. */
final class Months {
    private static final int COUNT = 6;

    private Months() {}

    /** Sáu tháng gần nhất, mới nhất ở đầu: {"2027-01", "Tháng 1/2027"}. */
    static String[][] recent() {
        Calendar month = Calendar.getInstance(TimeZone.getTimeZone("Asia/Ho_Chi_Minh"));
        month.set(Calendar.DATE, 1);
        String[][] options = new String[COUNT][];
        for (int i = 0; i < COUNT; i++) {
            int year = month.get(Calendar.YEAR), number = month.get(Calendar.MONTH) + 1;
            options[i] = new String[]{String.format(Locale.US, "%04d-%02d", year, number), "Tháng " + number + "/" + year};
            month.add(Calendar.MONTH, -1);
        }
        return options;
    }
}
