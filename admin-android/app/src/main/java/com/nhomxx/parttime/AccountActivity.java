package com.nhomxx.parttime;

import android.content.Context;
import android.content.Intent;
import android.os.Bundle;
import android.view.View;
import android.view.inputmethod.EditorInfo;
import android.view.inputmethod.InputMethodManager;
import android.widget.EditText;
import android.widget.TextView;

import androidx.annotation.NonNull;
import androidx.appcompat.app.AppCompatActivity;

import com.google.android.material.button.MaterialButton;
import com.google.gson.JsonObject;

import java.util.function.Consumer;

import retrofit2.Call;
import retrofit2.Callback;
import retrofit2.Response;

/** Phần chung của đăng nhập, đăng ký và đặt lại mật khẩu: gửi một lần, báo đang gửi, báo lỗi. */
abstract class AccountActivity extends AppCompatActivity {
    static final String EMAIL = "email", NOTICE = "notice";

    /** Chưa đăng nhập nên các lời gọi này không mang token. */
    protected final ApiService api = ApiClient.create(ApiClient.BASE_URL, () -> "", used -> {}, () -> {});
    private Call<?> active;
    private MaterialButton submit;
    private CharSequence submitLabel;
    private TextView notice;

    @Override protected void attachBaseContext(Context base) { super.attachBaseContext(Compact.wrap(base)); }

    /** Gắn nút gửi và dòng thông báo. Phím Xong ở ô cuối cũng gửi. */
    protected void bindForm(MaterialButton button, TextView message, EditText last, Runnable onSubmit) {
        submit = button;
        submitLabel = button.getText();
        notice = message;
        button.setOnClickListener(v -> onSubmit.run());
        last.setOnEditorActionListener((view, action, event) -> {
            if (action != EditorInfo.IME_ACTION_DONE) return false;
            if (button.isEnabled()) onSubmit.run();
            return true;
        });
    }

    protected void setSubmitLabel(String label) {
        submitLabel = label;
        submit.setText(label);
    }

    protected void showNotice(String message, boolean problem) {
        notice.setVisibility(message == null ? View.GONE : View.VISIBLE);
        notice.setText(message);
        notice.setTextColor(getColor(problem ? R.color.danger : R.color.success));
        notice.setBackgroundResource(problem ? R.drawable.notice_problem : R.drawable.notice_done);
    }

    protected boolean isBusy() { return active != null; }

    /** onFail nhận mã lỗi của máy chủ, hoặc 0 khi không có mạng. */
    protected interface Failure { void accept(int status, String message); }

    protected <T> void request(Call<T> call, String busyLabel, Consumer<T> onDone, Failure onFail) {
        if (active != null) return;
        active = call;
        if (submit != null) {
            submit.setEnabled(false);
            submit.setText(busyLabel);
            showNotice(null, false);
            hideKeyboard();
        }
        call.enqueue(new Callback<>() {
            @Override public void onResponse(@NonNull Call<T> call, @NonNull Response<T> response) {
                if (!finished(call)) return;
                if (response.isSuccessful()) onDone.accept(response.body());
                else onFail.accept(response.code(), response.code() == 429
                        ? "Bạn thử quá nhiều lần. Hãy đợi vài phút." : ApiClient.extractError(response));
            }
            @Override public void onFailure(@NonNull Call<T> call, @NonNull Throwable error) {
                if (finished(call)) onFail.accept(0, "Không kết nối được máy chủ. Kiểm tra mạng rồi thử lại.");
            }
        });
    }

    protected <T> void request(Call<T> call, String busyLabel, Consumer<T> onDone) {
        request(call, busyLabel, onDone, (status, message) -> showNotice(message, true));
    }

    private boolean finished(Call<?> call) {
        if (call != active || isDestroyed()) return false;
        active = null;
        if (submit != null) {
            submit.setEnabled(true);
            submit.setText(submitLabel);
        }
        return true;
    }

    private void hideKeyboard() {
        View focus = getCurrentFocus();
        if (focus != null) getSystemService(InputMethodManager.class).hideSoftInputFromWindow(focus.getWindowToken(), 0);
    }

    protected static JsonObject json(String... pairs) {
        JsonObject body = new JsonObject();
        for (int i = 0; i < pairs.length; i += 2) body.addProperty(pairs[i], pairs[i + 1]);
        return body;
    }

    /** Quay về đăng nhập, điền sẵn email và hiện lời nhắn. */
    protected void backToLogin(String email, String message) {
        setResult(RESULT_OK, new Intent().putExtra(EMAIL, email).putExtra(NOTICE, message));
        finish();
    }

    @Override protected void onCreate(Bundle state) {
        super.onCreate(state);
        androidx.core.view.WindowCompat.setDecorFitsSystemWindows(getWindow(), false);
    }

    @Override protected void onDestroy() {
        if (active != null) active.cancel();
        active = null;
        super.onDestroy();
    }
}
