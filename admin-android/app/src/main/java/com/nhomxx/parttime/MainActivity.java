package com.nhomxx.parttime;

import android.content.Intent;
import android.os.Bundle;
import android.text.InputType;
import android.util.Log;
import android.util.Patterns;
import android.view.View;
import android.widget.Button;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.ProgressBar;
import android.widget.ScrollView;
import android.view.inputmethod.EditorInfo;
import android.widget.TextView;
import android.widget.Toast;

import androidx.annotation.NonNull;
import androidx.appcompat.app.AlertDialog;
import androidx.appcompat.app.AppCompatActivity;

import com.google.android.material.textfield.TextInputEditText;
import com.google.android.material.dialog.MaterialAlertDialogBuilder;
import com.google.gson.JsonObject;

import java.nio.charset.StandardCharsets;

import retrofit2.Call;
import retrofit2.Callback;
import retrofit2.Response;

public class MainActivity extends AppCompatActivity {
    private static final String TAG = "NHOMXX_MainActivity";
    private static final String STATE_EMAIL = "state_email";
    private static final String STATE_PASSWORD = "state_password";

    private TextInputEditText emailInput;
    private TextInputEditText passwordInput;
    private ProgressBar loginProgress;
    private Button loginButton;
    private Button registerEmployerButton;
    private Button configApiButton;
    private TextView loginError;
    private Session session;
    private Call<JsonObject> activeCall;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        session = new Session(this);
        if (session.isLoggedIn()) {
            openDashboard();
            return;
        }

        AppUi.showScreen(this, R.layout.activity_login);

        emailInput = findViewById(R.id.emailInput);
        passwordInput = findViewById(R.id.passwordInput);
        loginProgress = findViewById(R.id.loginProgress);
        loginButton = findViewById(R.id.loginButton);
        registerEmployerButton = findViewById(R.id.registerEmployerButton);
        configApiButton = findViewById(R.id.configApiButton);
        loginError = findViewById(R.id.loginError);

        if (savedInstanceState != null) {
            emailInput.setText(savedInstanceState.getString(STATE_EMAIL, ""));
            passwordInput.setText(savedInstanceState.getString(STATE_PASSWORD, ""));
        }

        passwordInput.setOnEditorActionListener((view, action, event) -> {
            if (action != EditorInfo.IME_ACTION_DONE || !loginButton.isEnabled()) return false;
            attemptLogin();
            return true;
        });
        loginButton.setOnClickListener(v -> attemptLogin());
        registerEmployerButton.setOnClickListener(v -> showRegisterEmployerDialog());
        configApiButton.setOnClickListener(v -> showApiConfigDialog());
    }

    @Override
    protected void onSaveInstanceState(@NonNull Bundle outState) {
        super.onSaveInstanceState(outState);
        if (emailInput != null && emailInput.getText() != null) {
            outState.putString(STATE_EMAIL, emailInput.getText().toString());
        }
        if (passwordInput != null && passwordInput.getText() != null) {
            outState.putString(STATE_PASSWORD, passwordInput.getText().toString());
        }
    }

    @Override
    protected void onDestroy() {
        if (activeCall != null) {
            activeCall.cancel();
        }
        super.onDestroy();
    }

    private void attemptLogin() {
        String email = emailInput.getText() == null ? "" : emailInput.getText().toString().trim();
        String password = passwordInput.getText() == null ? "" : passwordInput.getText().toString();

        if (!Patterns.EMAIL_ADDRESS.matcher(email).matches()) {
            emailInput.setError("Email không hợp lệ");
            emailInput.requestFocus();
            return;
        }
        if (password.isEmpty()) {
            passwordInput.setError("Vui lòng nhập mật khẩu");
            passwordInput.requestFocus();
            return;
        }

        setLoading(true);
        loginError.setText("");

        JsonObject payload = new JsonObject();
        payload.addProperty("email", email);
        payload.addProperty("password", password);

        activeCall = ApiClient.getService(this).login(payload);
        activeCall.enqueue(new Callback<>() {
            @Override
            public void onResponse(@NonNull Call<JsonObject> call, @NonNull Response<JsonObject> response) {
                setLoading(false);
                if (!response.isSuccessful() || response.body() == null) {
                    loginError.setText(ApiClient.extractError(response));
                    return;
                }
                JsonObject body = response.body();
                String token = body.has("token") ? body.get("token").getAsString() : "";
                JsonObject user = body.has("user") && body.get("user").isJsonObject()
                        ? body.getAsJsonObject("user")
                        : null;
                if (token.isEmpty() || user == null) {
                    loginError.setText("Phản hồi đăng nhập không hợp lệ.");
                    return;
                }
                String role = user.has("role") ? user.get("role").getAsString() : "";
                String fullName = user.has("fullName") ? user.get("fullName").getAsString() : "";
                String userEmail = user.has("email") ? user.get("email").getAsString() : email;

                if (!"QUAN_TRI".equals(role) && !"NHA_TUYEN_DUNG".equals(role)) {
                    loginError.setText("Tài khoản sinh viên vui lòng sử dụng ứng dụng Flutter Sinh viên.");
                    return;
                }
                session.saveLogin(token, role, fullName, userEmail);
                openDashboard();
            }

            @Override
            public void onFailure(@NonNull Call<JsonObject> call, @NonNull Throwable t) {
                if (call.isCanceled()) return;
                Log.w(TAG, "Login failed", t);
                setLoading(false);
                loginError.setText("Không thể kết nối máy chủ. Kiểm tra Wi-Fi/mạng và địa chỉ API.");
            }
        });
    }

    private void showRegisterEmployerDialog() {
        LinearLayout container = new LinearLayout(this);
        container.setOrientation(LinearLayout.VERTICAL);
        int pad = Math.round(16 * getResources().getDisplayMetrics().density);
        container.setPadding(pad, pad / 2, pad, 0);

        EditText fullNameEt = AppUi.addField(container, "Họ tên người đại diện");

        EditText emailEt = AppUi.addField(container, "Email đăng nhập");
        emailEt.setInputType(InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_VARIATION_EMAIL_ADDRESS);

        EditText phoneEt = AppUi.addField(container, "Số điện thoại");
        phoneEt.setInputType(InputType.TYPE_CLASS_PHONE);

        EditText passwordEt = AppUi.addField(container, "Mật khẩu (tối thiểu 8 ký tự)");
        passwordEt.setInputType(InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_VARIATION_PASSWORD);

        ScrollView scroll = new ScrollView(this);
        scroll.addView(container);
        AlertDialog dialog = new MaterialAlertDialogBuilder(this)
                .setTitle("Đăng ký nhà tuyển dụng")
                .setView(scroll)
                .setNegativeButton("Hủy", null)
                .setPositiveButton("Đăng ký", null)
                .create();

        dialog.setOnShowListener(d -> {
            Button okBtn = dialog.getButton(AlertDialog.BUTTON_POSITIVE);
            okBtn.setOnClickListener(v -> {
                String fullName = fullNameEt.getText().toString().trim();
                String email = emailEt.getText().toString().trim();
                String phone = phoneEt.getText().toString().trim();
                String password = passwordEt.getText().toString();

                if (fullName.isEmpty()) {
                    fullNameEt.setError("Bắt buộc nhập họ tên");
                    return;
                }
                if (!Patterns.EMAIL_ADDRESS.matcher(email).matches()) {
                    emailEt.setError("Email không hợp lệ");
                    return;
                }
                if (password.length() < 8 || password.getBytes(StandardCharsets.UTF_8).length > 72) {
                    passwordEt.setError("Mật khẩu từ 8 ký tự (tối đa 72 byte)");
                    return;
                }

                okBtn.setEnabled(false);
                JsonObject body = new JsonObject();
                body.addProperty("fullName", fullName);
                body.addProperty("email", email);
                body.addProperty("phone", phone);
                body.addProperty("password", password);
                body.addProperty("role", "NHA_TUYEN_DUNG");

                ApiClient.getService(this).register(body).enqueue(new Callback<>() {
                    @Override
                    public void onResponse(@NonNull Call<JsonObject> call, @NonNull Response<JsonObject> response) {
                        okBtn.setEnabled(true);
                        if (!response.isSuccessful()) {
                            Toast.makeText(MainActivity.this, ApiClient.extractError(response), Toast.LENGTH_LONG).show();
                            return;
                        }
                        dialog.dismiss();
                        emailInput.setText(email);
                        passwordInput.setText(password);
                        Toast.makeText(MainActivity.this, "Đăng ký thành công! Vui lòng đăng nhập và cập nhật hồ sơ doanh nghiệp.", Toast.LENGTH_LONG).show();
                    }

                    @Override
                    public void onFailure(@NonNull Call<JsonObject> call, @NonNull Throwable t) {
                        okBtn.setEnabled(true);
                        Toast.makeText(MainActivity.this, "Không thể kết nối máy chủ.", Toast.LENGTH_LONG).show();
                    }
                });
            });
        });
        dialog.show();
    }

    private void showApiConfigDialog() {

        int pad = Math.round(16 * getResources().getDisplayMetrics().density);
        LinearLayout box = new LinearLayout(this);
        box.setPadding(pad, pad / 2, pad, 0);
        EditText urlEt = AppUi.addField(box, "Địa chỉ API");
        urlEt.setInputType(InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_VARIATION_URI);
        urlEt.setText(session.getApiBaseUrl());

        AlertDialog dialog = new MaterialAlertDialogBuilder(this)
                .setTitle("Cấu hình địa chỉ API")
                .setMessage("Emulator: http://10.0.2.2:3000/api/\nĐể trống để dùng mặc định.")
                .setView(box)
                .setNegativeButton("Hủy", null)
                .setPositiveButton("Lưu", null)
                .create();

        dialog.setOnShowListener(d -> dialog.getButton(AlertDialog.BUTTON_POSITIVE).setOnClickListener(v -> {
            String value = urlEt.getText().toString().trim();
            if (!value.isEmpty() && !value.startsWith("http://") && !value.startsWith("https://")) {
                urlEt.setError("URL phải bắt đầu bằng http:// hoặc https://");
                return;
            }
            session.setApiBaseUrl(value);
            ApiClient.reset();
            dialog.dismiss();
            Toast.makeText(MainActivity.this, "API: " + session.getApiBaseUrl(), Toast.LENGTH_SHORT).show();
        }));
        dialog.show();
    }

    private void setLoading(boolean loading) {
        loginProgress.setVisibility(loading ? View.VISIBLE : View.GONE);
        loginButton.setEnabled(!loading);
        registerEmployerButton.setEnabled(!loading);
    }

    private void openDashboard() {
        Intent intent = new Intent(this, DashboardActivity.class);
        startActivity(intent);
        finish();
    }
}
