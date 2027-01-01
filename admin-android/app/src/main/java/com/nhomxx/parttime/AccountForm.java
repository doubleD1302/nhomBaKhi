package com.nhomxx.parttime;

import android.text.Editable;
import android.text.TextWatcher;
import android.widget.EditText;

import com.google.android.material.textfield.TextInputLayout;

import java.nio.charset.StandardCharsets;

/** Quy tắc nhập tài khoản, giống máy chủ. Hàm kiểm tra trả về null khi hợp lệ. */
final class AccountForm {
    private AccountForm() {}

    static String email(String value) {
        if (value.isEmpty()) return "Vui lòng nhập email";
        if (value.length() > 254) return "Email tối đa 254 ký tự";
        return value.matches("[^\\s@]+@[^\\s@]+\\.[^\\s@]+") ? null : "Email không đúng định dạng";
    }

    static String password(String value) {
        if (value.isEmpty()) return "Vui lòng nhập mật khẩu";
        if (value.length() < 8) return "Mật khẩu cần ít nhất 8 ký tự";
        return value.getBytes(StandardCharsets.UTF_8).length > 72 ? "Mật khẩu quá dài" : null;
    }

    static String fullName(String value) {
        if (value.isEmpty()) return "Vui lòng nhập họ tên";
        return value.length() > 150 ? "Họ tên tối đa 150 ký tự" : null;
    }

    static String phone(String value) {
        return value.isEmpty() || value.matches("\\+?[0-9]{9,15}") ? null
                : "Nhập 9–15 chữ số, có thể bắt đầu bằng +";
    }

    static String code(String value) {
        return value.matches("[0-9]{8}") ? null : "Mã gồm 8 chữ số";
    }

    static String text(TextInputLayout field) {
        EditText input = field.getEditText();
        return input == null ? "" : input.getText().toString();
    }

    /** Báo lỗi ngay dưới ô. Ô sai đầu tiên được chọn để sửa. */
    static boolean check(boolean validSoFar, TextInputLayout field, String problem) {
        field.setError(problem);
        field.setErrorEnabled(problem != null);
        if (problem != null && validSoFar) field.requestFocus();
        return validSoFar && problem == null;
    }

    /** Sửa ô nào thì xóa lỗi của ô đó. */
    static void clearWhenEdited(TextInputLayout... fields) {
        for (TextInputLayout field : fields) {
            EditText input = field.getEditText();
            if (input == null) continue;
            input.addTextChangedListener(new TextWatcher() {
                @Override public void beforeTextChanged(CharSequence s, int start, int count, int after) {}
                @Override public void onTextChanged(CharSequence s, int start, int before, int count) {
                    if (field.getError() != null) check(true, field, null);
                }
                @Override public void afterTextChanged(Editable s) {}
            });
        }
    }
}
