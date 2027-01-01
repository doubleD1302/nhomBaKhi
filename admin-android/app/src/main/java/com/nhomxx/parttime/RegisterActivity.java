package com.nhomxx.parttime;

import android.os.Bundle;

import com.google.android.material.textfield.TextInputLayout;
import com.google.gson.JsonObject;

/** Nhà tuyển dụng tự tạo tài khoản. Tài khoản quản trị do hệ thống cấp nên không có ở đây. */
public class RegisterActivity extends AccountActivity {
    private TextInputLayout nameField, phoneField, emailField, passwordField;

    @Override protected void onCreate(Bundle state) {
        super.onCreate(state);
        setContentView(R.layout.activity_register);
        AppUi.fitWindow(findViewById(android.R.id.content));
        nameField = findViewById(R.id.nameField);
        phoneField = findViewById(R.id.phoneField);
        emailField = findViewById(R.id.emailField);
        passwordField = findViewById(R.id.passwordField);
        AccountForm.clearWhenEdited(nameField, phoneField, emailField, passwordField);
        bindForm(findViewById(R.id.registerSubmit), findViewById(R.id.registerNotice),
                passwordField.getEditText(), this::register);
        findViewById(R.id.backButton).setOnClickListener(v -> finish());
        findViewById(R.id.termsLink).setOnClickListener(v -> Session.openSite(this, "/terms"));
    }

    private void register() {
        String name = AccountForm.text(nameField).trim(), phone = AccountForm.text(phoneField).trim();
        String email = AccountForm.text(emailField).trim(), password = AccountForm.text(passwordField);
        boolean valid = AccountForm.check(true, nameField, AccountForm.fullName(name));
        valid = AccountForm.check(valid, phoneField, AccountForm.phone(phone));
        valid = AccountForm.check(valid, emailField, AccountForm.email(email));
        valid = AccountForm.check(valid, passwordField, AccountForm.password(password));
        if (!valid) return;
        request(api.register(json("fullName", name, "phone", phone, "email", email,
                "password", password, "role", Session.EMPLOYER)), "Đang tạo tài khoản…",
                created -> signIn(email, password));
    }

    /** Tạo xong thì vào luôn. Nếu bước này lỗi, tài khoản vẫn đã có nên chỉ cần đăng nhập. */
    private void signIn(String email, String password) {
        request(api.login(json("email", email, "password", password)), "Đang đăng nhập…", body -> {
            String token = body == null ? "" : ManagementActivity.str(body, "token");
            if (token.isEmpty()) {
                created(email);
                return;
            }
            new TokenStore(this).write(token);
            setResult(RESULT_OK, new android.content.Intent());
            finish();
        }, (status, message) -> created(email));
    }

    private void created(String email) { backToLogin(email, "Đã tạo tài khoản. Mời bạn đăng nhập."); }
}
