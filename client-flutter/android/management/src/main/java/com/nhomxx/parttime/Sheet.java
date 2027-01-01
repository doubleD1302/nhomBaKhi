package com.nhomxx.parttime;

import android.content.res.ColorStateList;
import android.graphics.Typeface;
import android.text.InputType;
import android.util.TypedValue;
import android.view.Gravity;
import android.view.View;
import android.widget.EditText;
import android.widget.ImageView;
import android.widget.LinearLayout;
import android.widget.TextView;

import androidx.core.widget.NestedScrollView;

import com.google.android.material.bottomsheet.BottomSheetBehavior;
import com.google.android.material.bottomsheet.BottomSheetDialog;
import com.google.android.material.button.MaterialButton;
import com.google.android.material.color.MaterialColors;

import java.util.function.BooleanSupplier;
import java.util.function.Consumer;

/**
 * Bảng trượt từ đáy. Mọi menu, xác nhận và biểu mẫu đều dùng lớp này nên trông giống nhau.
 * Chỉ có tối đa một nút ở đáy. Vuốt xuống, bấm ra ngoài hoặc nút quay lại để đóng.
 */
final class Sheet {
    static final String OTHER = "Lý do khác…";

    private final ManagementActivity host;
    private final BottomSheetDialog dialog;
    private final LinearLayout frame;
    private final LinearLayout body;

    Sheet(ManagementActivity host, String title) {
        this.host = host;
        dialog = new BottomSheetDialog(host);
        frame = column();
        View handle = new View(host);
        handle.setBackgroundResource(R.drawable.sheet_handle);
        LinearLayout.LayoutParams handleSize = new LinearLayout.LayoutParams(dp(36), dp(4));
        handleSize.gravity = Gravity.CENTER_HORIZONTAL;
        handleSize.topMargin = dp(10);
        frame.addView(handle, handleSize);

        body = column();
        body.setPadding(dp(20), dp(16), dp(20), dp(16));
        NestedScrollView scroll = new NestedScrollView(host);
        scroll.addView(body, -1, -2);
        frame.addView(scroll, new LinearLayout.LayoutParams(-1, 0, 1));

        TextView heading = JobEditor.label(host, title, 18);
        heading.setLetterSpacing(-.015f);
        body.addView(heading, -1, -2);
    }

    /** Dòng giải thích dưới tiêu đề. */
    Sheet note(String text) {
        if (text == null || text.isEmpty()) return this;
        TextView view = JobEditor.label(host, text, 14);
        view.setLineSpacing(dp(3), 1);
        view.setTextIsSelectable(true);
        return add(view, 6);
    }

    Sheet add(View view, int topMargin) {
        LinearLayout.LayoutParams params = new LinearLayout.LayoutParams(-1, -2);
        params.topMargin = dp(topMargin);
        body.addView(view, params);
        return this;
    }

    /** Một dòng trong menu. icon bằng 0 là không có hình. */
    Sheet option(int icon, String label, boolean danger, Runnable onPick) {
        return row(icon, label, danger, false, onPick);
    }

    /** Một dòng để chọn, dòng đang chọn có dấu tích. */
    Sheet choice(String label, boolean selected, Runnable onPick) {
        return row(0, label, false, selected, onPick);
    }

    private Sheet row(int icon, String label, boolean danger, boolean selected, Runnable onPick) {
        int accent = accent();
        LinearLayout row = new LinearLayout(host);
        row.setGravity(Gravity.CENTER_VERTICAL);
        row.setMinimumHeight(dp(48));
        row.setPadding(dp(4), 0, dp(4), 0);
        TypedValue ripple = new TypedValue();
        host.getTheme().resolveAttribute(android.R.attr.selectableItemBackground, ripple, true);
        row.setBackgroundResource(ripple.resourceId);
        if (icon != 0) row.addView(image(icon, danger ? host.getColor(R.color.danger) : accent, dp(14)));
        TextView text = JobEditor.label(host, label, 15);
        text.setTextColor(danger ? host.getColor(R.color.danger)
                : selected ? accent : host.getColor(R.color.text_primary));
        text.setTypeface(Typeface.create("sans-serif-medium", Typeface.NORMAL));
        text.setPadding(0, dp(8), 0, dp(8));
        row.addView(text, new LinearLayout.LayoutParams(0, -2, 1));
        if (selected) row.addView(image(R.drawable.ic_check, accent, 0));
        row.setSelected(selected);
        row.setOnClickListener(v -> {
            dialog.dismiss();
            onPick.run();
        });
        return add(row, body.getChildCount() == 1 ? 8 : 0);
    }

    private ImageView image(int icon, int color, int endMargin) {
        ImageView image = new ImageView(host);
        image.setImageResource(icon);
        image.setColorFilter(color);
        LinearLayout.LayoutParams size = new LinearLayout.LayoutParams(dp(21), dp(21));
        size.setMarginEnd(endMargin);
        image.setLayoutParams(size);
        return image;
    }

    /** Nút chính ở đáy. onPress trả về false thì giữ bảng lại, ví dụ khi còn thiếu thông tin. */
    Sheet button(String label, boolean danger, BooleanSupplier onPress) {
        MaterialButton button = new MaterialButton(host);
        button.setText(label);
        if (danger) {
            button.setBackgroundTintList(ColorStateList.valueOf(host.getColor(R.color.danger)));
            button.setTextColor(host.getColor(R.color.surface));
        }
        button.setOnClickListener(v -> { if (onPress.getAsBoolean()) dialog.dismiss(); });
        LinearLayout.LayoutParams params = new LinearLayout.LayoutParams(-1, -2);
        params.setMargins(dp(20), 0, dp(20), dp(14));
        frame.addView(button, params);
        return this;
    }

    Sheet show() {
        dialog.setContentView(frame);
        dialog.getBehavior().setSkipCollapsed(true);
        dialog.getBehavior().setState(BottomSheetBehavior.STATE_EXPANDED);
        dialog.show();
        return this;
    }

    void dismiss() { dialog.dismiss(); }

    private LinearLayout column() {
        LinearLayout column = new LinearLayout(host);
        column.setOrientation(LinearLayout.VERTICAL);
        return column;
    }

    private int accent() { return MaterialColors.getColor(host, androidx.appcompat.R.attr.colorPrimary, 0); }

    private int dp(int value) { return Math.round(value * host.getResources().getDisplayMetrics().density); }

    // Ba kiểu hay dùng.

    static void confirm(ManagementActivity host, String title, String note, String action, boolean danger, Runnable onYes) {
        new Sheet(host, title).note(note).button(action, danger, () -> {
            onYes.run();
            return true;
        }).show();
    }

    /** Chọn lý do có sẵn là gửi luôn. "Lý do khác…" mở ô nhập. */
    static void reason(ManagementActivity host, String title, String[] reasons, String action, Consumer<String> onPick) {
        Sheet sheet = new Sheet(host, title);
        for (String reason : reasons) sheet.choice(reason, false, () -> onPick.accept(reason));
        sheet.choice(OTHER, false, () -> ask(host, title, "Nhập lý do", action, 300, onPick)).show();
    }

    static void ask(ManagementActivity host, String title, String hint, String action, int maxLength,
                    Consumer<String> onSubmit) {
        LinearLayout form = new LinearLayout(host);
        form.setOrientation(LinearLayout.VERTICAL);
        EditText input = AppUi.addField(form, hint);
        input.setInputType(InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_FLAG_CAP_SENTENCES
                | InputType.TYPE_TEXT_FLAG_MULTI_LINE);
        new Sheet(host, title).add(form, 4).button(action, false, () -> {
            String value = input.getText().toString().trim();
            if (value.isEmpty() || value.length() > maxLength) {
                input.setError(value.isEmpty() ? "Chưa nhập nội dung" : "Tối đa " + maxLength + " ký tự");
                return false;
            }
            onSubmit.accept(value);
            return true;
        }).show();
        input.requestFocus();
    }
}
