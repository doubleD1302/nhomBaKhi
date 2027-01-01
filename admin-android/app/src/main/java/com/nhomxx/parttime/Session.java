package com.nhomxx.parttime;

import android.app.Activity;
import android.content.Intent;
import android.net.Uri;
import android.os.Handler;
import android.os.Looper;
import android.widget.Toast;

import com.google.gson.JsonObject;

import java.util.ArrayList;
import java.util.LinkedHashSet;
import java.util.Set;
import java.util.concurrent.atomic.AtomicLong;

/**
 * Phiên đang mở, nằm trong bộ nhớ và dùng chung cho mọi màn hình quản lý.
 * LoginActivity luôn nằm dưới cùng và nhận kết quả khi phiên kết thúc.
 */
public final class Session {
    static final int LOGGED_OUT = Activity.RESULT_FIRST_USER;
    static final int EXPIRED = Activity.RESULT_FIRST_USER + 1;
    static final String ADMIN = "QUAN_TRI", EMPLOYER = "NHA_TUYEN_DUNG";

    private static Session current;
    private final Set<ManagementActivity> screens = new LinkedHashSet<>();
    private final TokenStore store;
    private final String role, fullName, email;
    private volatile String token;
    final ApiService api;
    /** Tăng sau mỗi thao tác ghi để màn hình khác biết cần tải lại. */
    final AtomicLong changes = new AtomicLong();

    private Session(TokenStore store, JsonObject user, String token) {
        this.store = store;
        this.token = token;
        role = ManagementActivity.str(user, "role");
        fullName = ManagementActivity.str(user, "fullName");
        email = ManagementActivity.str(user, "email");
        if (!allows(role) || token.isEmpty()) throw new IllegalArgumentException("Invalid management session");
        api = ApiClient.create(ApiClient.BASE_URL, () -> this.token,
                used -> new Handler(Looper.getMainLooper()).post(() -> {
                    // Yêu cầu cũ mang token trước khi đổi mật khẩu không được đóng phiên mới.
                    if (used.equals(this.token)) end(EXPIRED);
                }), changes::incrementAndGet);
    }

    static boolean allows(String role) { return ADMIN.equals(role) || EMPLOYER.equals(role); }

    static void launch(Activity host, int request, JsonObject user, String token) {
        Session next = new Session(new TokenStore(host), user, token);
        if (current != null) current.end(Activity.RESULT_CANCELED);
        current = next;
        host.startActivityForResult(new Intent(host, DashboardActivity.class), request);
    }

    static Session current() { return current; }

    void attach(ManagementActivity screen) { screens.add(screen); }

    void detach(ManagementActivity screen) { screens.remove(screen); }

    /** Máy chủ cấp token mới sau khi đổi mật khẩu, token cũ hết hiệu lực ngay. */
    void renew(String next) {
        if (next.isEmpty()) return;
        token = next;
        store.write(next);
    }

    void end(int result) {
        // Phản hồi muộn của phiên cũ không được đóng phiên mới hơn.
        if (this != current) return;
        current = null;
        if (result == LOGGED_OUT || result == EXPIRED) store.clear();
        ArrayList<ManagementActivity> stack = new ArrayList<>(screens);
        screens.clear();
        for (int i = stack.size() - 1; i >= 0; --i) {
            Activity screen = stack.get(i);
            screen.setResult(result);
            screen.finish();
        }
    }

    void openPage(Activity owner, String path) { openSite(owner, path); }

    /** Mở trang quyền riêng tư, điều khoản hoặc xóa tài khoản bằng trình duyệt. */
    static void openSite(Activity owner, String path) {
        String url = ApiClient.SITE + path;
        try {
            owner.startActivity(new Intent(Intent.ACTION_VIEW, Uri.parse(url)));
        } catch (android.content.ActivityNotFoundException missing) {
            Toast.makeText(owner, url, Toast.LENGTH_LONG).show();
        }
    }

    public boolean isAdmin() { return ADMIN.equals(role); }

    public boolean isEmployer() { return EMPLOYER.equals(role); }

    public String getFullName() { return fullName; }

    public String getEmail() { return email; }
}
