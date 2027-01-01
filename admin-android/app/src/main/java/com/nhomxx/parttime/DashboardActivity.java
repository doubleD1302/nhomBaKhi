package com.nhomxx.parttime;

import android.content.Intent;
import android.os.Bundle;
import android.view.Gravity;
import android.view.View;
import android.widget.LinearLayout;
import android.widget.TextView;

import androidx.activity.OnBackPressedCallback;
import androidx.annotation.NonNull;
import androidx.swiperefreshlayout.widget.SwipeRefreshLayout;

import com.google.android.material.textfield.TextInputLayout;
import com.google.gson.JsonArray;
import com.google.gson.JsonElement;
import com.google.gson.JsonObject;

import java.util.ArrayList;
import java.util.Calendar;
import java.util.List;
import java.util.TimeZone;
import java.util.function.Consumer;

import retrofit2.Call;
import retrofit2.Callback;
import retrofit2.Response;

/** Trang chủ của quản trị viên và nhà tuyển dụng. */
public class DashboardActivity extends ManagementActivity {
    private static final long STALE_MS = 45_000;

    private final List<Call<?>> calls = new ArrayList<>();
    private SwipeRefreshLayout swipe;
    private TextView problem;
    private NoticeBell bell;
    private long lastLoad, revision = -1;
    private int waiting;
    private boolean failed;

    @Override protected boolean canOpen(Session session) { return session.isAdmin() || session.isEmployer(); }

    @Override protected void onReady(Bundle state) {
        AppUi.showScreen(this, session.isAdmin() ? R.layout.activity_dashboard : R.layout.activity_employer_dashboard);
        getOnBackPressedDispatcher().addCallback(this, new OnBackPressedCallback(true) {
            @Override public void handleOnBackPressed() { moveTaskToBack(true); }
        });
        setText(R.id.dashboardGreeting, session.isAdmin() ? "Quản trị viên" : "Nhà tuyển dụng");
        setText(R.id.dashboardHeading, session.getFullName().isEmpty() ? session.getEmail() : session.getFullName());
        problem = findViewById(R.id.dashboardStats);
        problem.setOnClickListener(v -> loadOverview());
        swipe = findViewById(R.id.dashboardSwipe);
        swipe.setColorSchemeColors(getColor(session.isAdmin() ? R.color.brand : R.color.forest));
        swipe.setOnRefreshListener(this::loadOverview);
        bell = new NoticeBell(this, this::loadOverview);
        findViewById(R.id.menuButton).setOnClickListener(v -> showMenu());
        if (session.isAdmin()) bindAdmin();
        else bindEmployer();
    }

    private void bindAdmin() {
        open(R.id.kpiEmployersCard, new Intent(this, EmployersActivity.class));
        open(R.id.kpiJobsCard, new Intent(this, JobsActivity.class));
        open(R.id.kpiReportsCard, new Intent(this, ReportsActivity.class));
        open(R.id.kpiActiveJobsCard, new Intent(this, JobsActivity.class).putExtra(JobsActivity.SHOW_APPROVED, true));
        open(R.id.flaggedJobsRow, new Intent(this, JobsActivity.class).putExtra(JobsActivity.SHOW_FLAGGED, true));
        open(R.id.flaggedCommentsRow, new Intent(this, ReportsActivity.class).putExtra(ReportsActivity.SHOW_COMMENTS, true));
        open(R.id.timeRecordsButton, new Intent(this, TimeRecordsActivity.class));
        open(R.id.payrollButton, new Intent(this, PayrollActivity.class));
    }

    private void bindEmployer() {
        open(R.id.employerCompanyCard, new Intent(this, EmployerProfileActivity.class));
        open(R.id.kpiEmpPendingAppsCard, new Intent(this, EmployerApplicationsActivity.class).putExtra("pending", true));
        open(R.id.kpiEmpJobsCard, new Intent(this, EmployerJobsActivity.class));
        open(R.id.kpiEmpShiftsCard, new Intent(this, EmployerShiftsActivity.class));
        open(R.id.wageSheetButton, new Intent(this, WageSheetActivity.class));
    }

    private void open(int view, Intent screen) { findViewById(view).setOnClickListener(v -> startActivity(screen)); }

    private void setText(int view, String text) { ((TextView) findViewById(view)).setText(text); }

    private void showMenu() {
        Sheet sheet = new Sheet(this, session.getFullName().isEmpty() ? "Tài khoản" : session.getFullName())
                .note(session.getEmail());
        if (session.isAdmin()) sheet.option(R.drawable.ic_admin_category, "Thêm nhóm việc", false, this::addCategory);
        boolean dark = HakiAdmin.isDark(this);
        sheet.option(R.drawable.ic_key, "Đổi mật khẩu", false, this::changePassword);
        sheet.option(dark ? R.drawable.ic_light : R.drawable.ic_dark, dark ? "Giao diện sáng" : "Giao diện tối",
                false, () -> HakiAdmin.setDark(this, !dark));
        sheet.option(R.drawable.ic_logout, "Đăng xuất", true, () -> session.end(Session.LOGGED_OUT)).show();
    }

    private void changePassword() {
        LinearLayout form = new LinearLayout(this);
        form.setOrientation(LinearLayout.VERTICAL);
        TextInputLayout current = AppUi.addPassword(form, "Mật khẩu hiện tại");
        TextInputLayout next = AppUi.addPassword(form, "Mật khẩu mới, từ 8 ký tự");
        AccountForm.clearWhenEdited(current, next);
        Sheet sheet = new Sheet(this, "Đổi mật khẩu").note("Các thiết bị khác sẽ bị đăng xuất.").add(form, 4);
        sheet.button("Đổi mật khẩu", false, () -> {
            String before = AccountForm.text(current), after = AccountForm.text(next);
            boolean valid = AccountForm.check(true, current, before.isEmpty() ? "Chưa nhập mật khẩu hiện tại" : null);
            valid = AccountForm.check(valid, next, before.equals(after) && !after.isEmpty()
                    ? "Mật khẩu mới phải khác mật khẩu cũ" : AccountForm.password(after));
            if (!valid) return false;
            JsonObject body = new JsonObject();
            body.addProperty("currentPassword", before);
            body.addProperty("newPassword", after);
            send(session.api.changePassword(body), done -> {
                session.renew(str(done, "token"));
                sheet.dismiss();
                toast("Đã đổi mật khẩu");
            });
            return false;
        }).show();
    }

    private void addCategory() {
        Sheet.ask(this, "Thêm nhóm việc", "Tên nhóm việc, ví dụ Pha chế", "Thêm", 100, name -> {
            JsonObject body = new JsonObject();
            body.addProperty("name", name);
            send(session.api.createCategory(body), done -> toast("Đã thêm nhóm việc " + name));
        });
    }

    @Override protected void onResume() {
        super.onResume();
        if (session == null || session != Session.current() || isFinishing()) return;
        if (session.isEmployer()) photos.bind(findViewById(R.id.companyLogo), logoKey(), R.drawable.storefront);
        boolean stale = android.os.SystemClock.elapsedRealtime() - lastLoad > STALE_MS;
        if (session.changes.get() != revision || stale || failed) loadOverview();
        bell.start();
    }

    @Override protected void onPause() {
        if (bell != null) bell.stop();
        super.onPause();
    }

    @Override protected void onDestroy() {
        cancelCalls();
        super.onDestroy();
    }

    private void cancelCalls() {
        for (Call<?> call : calls) call.cancel();
        calls.clear();
    }

    private void loadOverview() {
        cancelCalls();
        lastLoad = android.os.SystemClock.elapsedRealtime();
        revision = session.changes.get();
        waiting = 0;
        failed = false;
        problem.setVisibility(View.GONE);
        if (session.isAdmin()) {
            fetch(session.api.getAdminDashboard(), this::showAdmin);
        } else {
            fetch(session.api.getEmployerProfile(), this::showCompany);
            fetch(session.api.getMyJobs(), jobs -> setText(R.id.statEmpJobs, String.valueOf(jobs.size())));
            fetch(session.api.getEmployerShifts(), this::showShifts);
            fetch(session.api.getEmployerApplications(), this::showApplications);
        }
    }

    /** Các phần tải song song. Phần nào lỗi thì báo một dòng, các phần khác vẫn hiện. */
    private <T> void fetch(Call<T> call, Consumer<T> onLoaded) {
        waiting++;
        calls.add(call);
        call.enqueue(new Callback<>() {
            @Override public void onResponse(@NonNull Call<T> call, @NonNull Response<T> response) {
                if (call.isCanceled() || isDestroyed() || response.code() == 401) return;
                if (response.isSuccessful() && response.body() != null) onLoaded.accept(response.body());
                else failed = true;
                finished();
            }
            @Override public void onFailure(@NonNull Call<T> call, @NonNull Throwable error) {
                if (call.isCanceled() || isDestroyed()) return;
                failed = true;
                finished();
            }
        });
    }

    private void finished() {
        if (--waiting > 0) return;
        swipe.setRefreshing(false);
        problem.setVisibility(failed ? View.VISIBLE : View.GONE);
        problem.setText("Chưa tải đủ số liệu. Chạm để thử lại.");
    }

    private void showAdmin(JsonObject data) {
        int jobs = numInt(data, "pendingJobs"), companies = numInt(data, "pendingEmployers");
        int reports = numInt(data, "openReports"), comments = numInt(data, "flaggedComments");
        setText(R.id.statPendingJobs, String.valueOf(jobs));
        setText(R.id.statPendingEmployers, String.valueOf(companies));
        setText(R.id.statOpenReports, String.valueOf(reports));
        setText(R.id.statActiveJobs, String.valueOf(numInt(data, "activeJobs")));
        setText(R.id.statFlaggedJobs, String.valueOf(numInt(data, "flaggedJobs")));
        setText(R.id.statFlaggedComments, String.valueOf(comments));

        // Việc ảnh hưởng tới sinh viên nhiều nhất được đưa lên trước.
        int total = jobs + companies + reports + comments;
        setText(R.id.queueTitle, total == 0 ? "Đã xử lý hết" : total + " việc đang chờ");
        setText(R.id.queueAction, reports > 0 ? "Xem báo cáo vi phạm  →" : companies > 0 ? "Duyệt công ty  →"
                : jobs > 0 ? "Duyệt tin  →" : comments > 0 ? "Xem bình luận bị gắn cờ  →" : "Xem thống kê  →");
        Class<?> target = reports > 0 ? ReportsActivity.class : companies > 0 ? EmployersActivity.class
                : jobs > 0 ? JobsActivity.class : comments > 0 ? ReportsActivity.class : AnalyticsActivity.class;
        open(R.id.queueCard, new Intent(this, target)
                .putExtra(ReportsActivity.SHOW_COMMENTS, reports + companies + jobs == 0));
    }

    private void showCompany(JsonObject company) {
        String name = str(company, "companyName"), reason = str(company, "rejectionReason");
        setText(R.id.employerCompanyName, name.isEmpty() ? "Chưa có tên công ty" : name);
        boolean verified = company.get("verified").getAsBoolean();
        setText(R.id.employerStatus, verified ? "✓ Đã xác minh" : !reason.isEmpty() ? "Bị từ chối: " + reason
                : name.isEmpty() ? "Chạm để điền hồ sơ công ty" : "Đang chờ xác minh");
    }

    private void showApplications(JsonArray applications) {
        int pending = 0;
        for (JsonElement item : applications) {
            if ("CHO_DUYET".equals(str(item.getAsJsonObject(), "status"))) pending++;
        }
        setText(R.id.statEmpPendingApps, String.valueOf(pending));
    }

    private void showShifts(JsonArray shifts) {
        String today = AppUi.isoDate(Calendar.getInstance(TimeZone.getTimeZone("Asia/Ho_Chi_Minh")));
        LinearLayout panel = findViewById(R.id.todayShifts);
        panel.removeAllViews();
        int upcoming = 0;
        for (JsonElement item : shifts) {
            JsonObject shift = item.getAsJsonObject();
            int order = str(shift, "workDate").compareTo(today);
            if (order >= 0) upcoming++;
            if (order == 0) panel.addView(todayRow(shift));
        }
        setText(R.id.statEmpShifts, String.valueOf(upcoming));
        if (panel.getChildCount() == 0) {
            TextView empty = JobEditor.label(this, "Hôm nay không có ca nào", 14);
            empty.setPadding(dp(16), dp(16), dp(16), dp(16));
            panel.addView(empty);
        }
    }

    /** "08:00 – 12:00 · Pha chế" và "Đã vào ca 1/2 · 1 vi phạm". */
    private View todayRow(JsonObject shift) {
        int violations = numInt(shift, "violationCount");
        LinearLayout row = new LinearLayout(this);
        row.setOrientation(LinearLayout.VERTICAL);
        row.setGravity(Gravity.CENTER_VERTICAL);
        row.setPadding(dp(16), dp(11), dp(16), dp(11));
        TextView title = JobEditor.label(this, AppUi.shiftTimes(shift) + "  ·  " + str(shift, "title"), 14);
        title.setTextColor(getColor(R.color.text_primary));
        title.setTypeface(android.graphics.Typeface.DEFAULT_BOLD);
        title.setSingleLine();
        title.setEllipsize(android.text.TextUtils.TruncateAt.END);
        row.addView(title);
        TextView state = JobEditor.label(this, "Đã vào ca " + numInt(shift, "checkedInWorkers") + "/"
                + numInt(shift, "claimedWorkers") + (violations == 0 ? "" : "  ·  " + violations + " vi phạm"), 13);
        if (violations > 0) state.setTextColor(getColor(R.color.amber));
        state.setPadding(0, dp(2), 0, 0);
        row.addView(state);
        row.setOnClickListener(v -> startActivity(new Intent(this, ShiftAttendanceActivity.class)
                .putExtra(ShiftAttendanceActivity.SHIFT_ID, numInt(shift, "id"))));
        return row;
    }

    private int dp(int value) { return Math.round(value * getResources().getDisplayMetrics().density); }
}
