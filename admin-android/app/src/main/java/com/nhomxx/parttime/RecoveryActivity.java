package com.nhomxx.parttime;

import android.os.Bundle;
import android.view.View;
import android.widget.EditText;
import android.widget.TextView;

import com.google.android.material.textfield.TextInputLayout;

/** Đặt lại mật khẩu bằng mã 8 chữ số gửi qua email. */
public class RecoveryActivity extends AccountActivity {
    private static final String SENT = "sent";
    private TextInputLayout emailField, codeField, passwordField;
    private View codePanel;
    private TextView guide;
    private boolean sent;

    @Override protected void onCreate(Bundle state) {
        super.onCreate(state);
        setContentView(R.layout.activity_recovery);
        AppUi.fitWindow(findViewById(android.R.id.content));
        emailField = findViewById(R.id.emailField);
        codeField = findViewById(R.id.codeField);
        passwordField = findViewById(R.id.passwordField);
        codePanel = findViewById(R.id.codePanel);
        guide = findViewById(R.id.recoveryGuide);
        AccountForm.clearWhenEdited(emailField, codeField, passwordField);
        bindForm(findViewById(R.id.recoverySubmit), findViewById(R.id.recoveryNotice),
                passwordField.getEditText(), this::submit);
        EditText email = emailField.getEditText();
        if (email != null) {
            if (state == null) email.setText(getIntent().getStringExtra(EMAIL));
            email.setOnEditorActionListener((view, action, event) -> {
                if (sent || isBusy()) return false;
                submit();
                return true;
            });
        }
        findViewById(R.id.backButton).setOnClickListener(v -> finish());
        findViewById(R.id.changeEmail).setOnClickListener(v -> { if (!isBusy()) showStep(false); });
        showStep(state != null && state.getBoolean(SENT));
    }

    private void showStep(boolean codeSent) {
        sent = codeSent;
        codePanel.setVisibility(sent ? View.VISIBLE : View.GONE);
        findViewById(R.id.changeEmail).setVisibility(sent ? View.VISIBLE : View.GONE);
        emailField.setEnabled(!sent);
        setSubmitLabel(sent ? "Đổi mật khẩu" : "Gửi mã");
        guide.setText(!sent ? "Nhập email đã đăng ký để nhận mã."
                : BuildConfig.FLAVOR.equals("demo")
                ? "Xem mã ở cửa sổ máy chủ thử nghiệm. Mã có hiệu lực trong 10 phút."
                : "Nếu email đã đăng ký, mã sẽ tới trong ít phút và có hiệu lực 10 phút. Hãy xem cả thư rác.");
        showNotice(null, false);
    }

    private void submit() {
        String email = AccountForm.text(emailField).trim();
        if (!AccountForm.check(true, emailField, AccountForm.email(email))) return;
        if (!sent) {
            request(api.forgotPassword(json("email", email)), "Đang gửi mã…", done -> {
                showStep(true);
                codeField.requestFocus();
            });
            return;
        }
        String code = AccountForm.text(codeField).trim(), password = AccountForm.text(passwordField);
        boolean valid = AccountForm.check(true, codeField, AccountForm.code(code));
        valid = AccountForm.check(valid, passwordField, AccountForm.password(password));
        if (!valid) return;
        request(api.resetPassword(json("email", email, "code", code, "password", password)),
                "Đang đổi mật khẩu…", done -> backToLogin(email, "Đã đổi mật khẩu. Mời bạn đăng nhập."));
    }

    @Override protected void onSaveInstanceState(Bundle out) {
        super.onSaveInstanceState(out);
        out.putBoolean(SENT, sent);
    }
}
