package com.nhomxx.parttime;

import android.content.Intent;
import android.os.Bundle;
import android.view.View;
import android.widget.TextView;

import com.google.android.material.button.MaterialButton;
import com.google.android.material.textfield.TextInputLayout;
import com.google.gson.JsonObject;

/** Cửa vào của ứng dụng. Mở lại phiên đã lưu, hoặc đăng nhập cho quản trị viên và nhà tuyển dụng. */
public class LoginActivity extends AccountActivity {
    private static final int WORKSPACE = 1, ACCOUNT = 2;
    private static final String EXPIRED = "Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.";

    private TokenStore store;
    private View form, opening, openingProgress, openingActions;
    private TextView openingText;
    private TextInputLayout emailField, passwordField;

    @Override protected void onCreate(Bundle state) {
        super.onCreate(state);
        // Mở từ trình cài đặt rồi lại mở từ màn hình chính có thể tạo thêm một cửa vào nằm trên trang chủ.
        if (!isTaskRoot()) {
            finish();
            return;
        }
        store = new TokenStore(this);
        setContentView(R.layout.activity_login);
        AppUi.fitWindow(findViewById(android.R.id.content));
        form = findViewById(R.id.loginForm);
        opening = findViewById(R.id.openingPanel);
        openingText = findViewById(R.id.openingText);
        openingProgress = findViewById(R.id.openingProgress);
        openingActions = findViewById(R.id.openingActions);
        emailField = findViewById(R.id.emailField);
        passwordField = findViewById(R.id.passwordField);
        AccountForm.clearWhenEdited(emailField, passwordField);
        bindForm(findViewById(R.id.loginButton), findViewById(R.id.loginNotice),
                passwordField.getEditText(), this::signIn);

        findViewById(R.id.forgotButton).setOnClickListener(v -> open(RecoveryActivity.class));
        findViewById(R.id.registerButton).setOnClickListener(v -> open(RegisterActivity.class));
        findViewById(R.id.privacyLink).setOnClickListener(v -> Session.openSite(this, "/privacy"));
        findViewById(R.id.termsLink).setOnClickListener(v -> Session.openSite(this, "/terms"));
        findViewById(R.id.openingRetry).setOnClickListener(v -> restore());
        findViewById(R.id.openingSwitch).setOnClickListener(v -> {
            store.clear();
            showForm(null, false);
        });
        MaterialButton theme = findViewById(R.id.themeButton);
        boolean dark = HakiAdmin.isDark(this);
        theme.setIconResource(dark ? R.drawable.ic_light : R.drawable.ic_dark);
        theme.setContentDescription(dark ? "Giao diện sáng" : "Giao diện tối");
        theme.setOnClickListener(v -> { if (!isBusy()) HakiAdmin.setDark(this, !dark); });
        ((TextView) findViewById(R.id.versionText)).setText(getString(R.string.version_line, BuildConfig.VERSION_NAME));

        // Đổi giao diện sáng tối ở trang chủ cũng tạo lại màn hình này, khi đó phiên vẫn đang mở.
        if (Session.current() == null) restore();
    }

    private void open(Class<?> screen) {
        if (isBusy()) return;
        startActivityForResult(new Intent(this, screen)
                .putExtra(EMAIL, AccountForm.text(emailField).trim()), ACCOUNT);
    }

    private void showForm(String message, boolean problem) {
        opening.setVisibility(View.GONE);
        form.setVisibility(View.VISIBLE);
        showNotice(message, problem);
    }

    private void showOpening(String message, boolean failed) {
        form.setVisibility(View.GONE);
        opening.setVisibility(View.VISIBLE);
        openingText.setText(message);
        openingProgress.setVisibility(failed ? View.GONE : View.VISIBLE);
        openingActions.setVisibility(failed ? View.VISIBLE : View.GONE);
    }

    /** Hỏi lại máy chủ trước khi mở, vì tài khoản có thể đã bị khóa hoặc đổi vai trò. */
    private void restore() {
        String token = store.read();
        if (token.isEmpty()) {
            showForm(null, false);
            return;
        }
        showOpening("Đang mở trang quản lý…", false);
        ApiService saved = ApiClient.create(ApiClient.BASE_URL, () -> token, used -> {}, () -> {});
        request(saved.me(), "", body -> enter(body, token), (status, message) -> {
            if (status == 401) {
                store.clear();
                showForm(EXPIRED, true);
            } else showOpening(message, true);
        });
    }

    private void signIn() {
        String email = AccountForm.text(emailField).trim(), password = AccountForm.text(passwordField);
        boolean valid = AccountForm.check(true, emailField, AccountForm.email(email));
        valid = AccountForm.check(valid, passwordField, password.isEmpty() ? "Vui lòng nhập mật khẩu" : null);
        if (!valid) return;
        request(api.login(json("email", email, "password", password)), "Đang đăng nhập…",
                body -> enter(body, body == null ? "" : ManagementActivity.str(body, "token")));
    }

    private void enter(JsonObject body, String token) {
        JsonObject user = body == null ? null : body.getAsJsonObject("user");
        if (user == null || token.isEmpty()) {
            showForm("Phản hồi đăng nhập không hợp lệ.", true);
            return;
        }
        if (!Session.allows(ManagementActivity.str(user, "role"))) {
            store.clear();
            showForm("Đây là tài khoản sinh viên. Hãy dùng ứng dụng HakiJob dành cho sinh viên.", true);
            return;
        }
        store.write(token);
        if (passwordField.getEditText() != null) passwordField.getEditText().setText("");
        showOpening("Đang mở trang quản lý…", false);
        Session.launch(this, WORKSPACE, user, token);
    }

    @Override protected void onActivityResult(int request, int result, Intent data) {
        super.onActivityResult(request, result, data);
        if (isFinishing()) return;
        if (request == ACCOUNT && result == RESULT_OK && data != null) {
            String email = data.getStringExtra(EMAIL);
            if (email == null) {
                restore();
                return;
            }
            if (emailField.getEditText() != null) emailField.getEditText().setText(email);
            showForm(data.getStringExtra(NOTICE), false);
            passwordField.requestFocus();
        } else if (request == WORKSPACE) {
            if (result == Session.LOGGED_OUT) showForm(null, false);
            else if (result == Session.EXPIRED) showForm(EXPIRED, true);
            // Hệ thống đã thu hồi bộ nhớ của phiên, mở lại từ token đã lưu.
            else if (Session.current() == null && !isBusy()) restore();
        }
    }
}
