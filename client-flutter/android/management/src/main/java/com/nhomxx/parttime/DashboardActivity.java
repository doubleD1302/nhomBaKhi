package com.nhomxx.parttime;

import android.content.Intent;
import android.os.Bundle;
import android.util.Log;
import android.view.View;
import android.widget.Button;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.TextView;
import android.widget.Toast;

import androidx.annotation.NonNull;
import androidx.activity.OnBackPressedCallback;
import androidx.appcompat.app.AlertDialog;

import com.google.android.material.dialog.MaterialAlertDialogBuilder;
import com.google.gson.JsonArray;
import com.google.gson.JsonElement;
import com.google.gson.JsonObject;

import retrofit2.Call;
import retrofit2.Callback;
import retrofit2.Response;

public class DashboardActivity extends ManagementActivity {
    private static final String TAG = "NHOMXX_Dashboard";

    private long lastLoad, revision=-1;
    private int waiting;
    private boolean failed;
    private TextView dashboardHeading;
    private TextView dashboardStats;
    private TextView statPendingEmployers;
    private TextView statPendingJobs;
    private TextView statOpenReports;
    private TextView statActiveJobs;
    private TextView employerCompanyName;
    private TextView employerStatusBadge;
    private TextView employerVerifiedText;
    private TextView employerRejectionText;
    private TextView statEmpJobs;
    private TextView statEmpShifts;
    private TextView statEmpPendingApps;
    private Call<JsonObject> activeCall;
    private Call<JsonArray> empJobsCall;
    private Call<JsonArray> empShiftsCall;
    private Call<JsonArray> empAppsCall;

    @Override
    protected boolean canOpen(Session session) {
        return session.isAdmin() || session.isEmployer();
    }

    @Override
    protected void onReady(Bundle savedInstanceState) {
        AppUi.showScreen(this, session.isAdmin() ? R.layout.activity_dashboard
                : R.layout.activity_employer_dashboard);
        getOnBackPressedDispatcher().addCallback(this, new OnBackPressedCallback(true) {
            @Override
            public void handleOnBackPressed() {
                moveTaskToBack(true);
            }
        });
        dashboardStats = findViewById(R.id.dashboardStats);
        dashboardHeading = findViewById(R.id.dashboardHeading);

        Button refreshButton = findViewById(R.id.refreshDashboardButton);
        Button logoutButton = findViewById(R.id.logoutButton);

        refreshButton.setOnClickListener(v -> loadOverview());
        logoutButton.setOnClickListener(v -> confirmLogout());

        if (session.isAdmin()) {
            statPendingEmployers = findViewById(R.id.statPendingEmployers);
            statPendingJobs = findViewById(R.id.statPendingJobs);
            statOpenReports = findViewById(R.id.statOpenReports);
            statActiveJobs = findViewById(R.id.statActiveJobs);
            dashboardHeading.setText(session.getFullName().isEmpty() ? session.getEmail() : session.getFullName());
            bindAdminButtons();
        } else {
            employerCompanyName = findViewById(R.id.employerCompanyName);
            employerStatusBadge = findViewById(R.id.employerStatusBadge);
            employerVerifiedText = findViewById(R.id.employerVerifiedText);
            employerRejectionText = findViewById(R.id.employerRejectionText);
            statEmpJobs = findViewById(R.id.statEmpJobs);
            statEmpShifts = findViewById(R.id.statEmpShifts);
            statEmpPendingApps = findViewById(R.id.statEmpPendingApps);
            dashboardHeading.setText(session.getFullName().isEmpty() ? "Tuyển dụng" : session.getFullName());
            bindEmployerButtons();
        }
    }

    @Override
    protected void onResume() {
        super.onResume();
        if (session != null && session == Session.current() && !isFinishing()) {
            if (session.isEmployer()) photos.bind(findViewById(R.id.companyLogo),logoKey(),R.drawable.storefront);
            if (session.changes.get()!=revision || android.os.SystemClock.elapsedRealtime()-lastLoad>45000 || failed)
                loadOverview();
        }
    }

    @Override
    protected void onDestroy() {
        cancelActiveCalls();
        super.onDestroy();
    }

    private void cancelActiveCalls() {
        if (activeCall != null) activeCall.cancel();
        if (empJobsCall != null) empJobsCall.cancel();
        if (empShiftsCall != null) empShiftsCall.cancel();
        if (empAppsCall != null) empAppsCall.cancel();
    }

    private void bindAdminButtons() {
        findViewById(R.id.kpiEmployersCard).setOnClickListener(
                v -> startActivity(new Intent(this, EmployersActivity.class)));
        findViewById(R.id.kpiJobsCard).setOnClickListener(
                v -> startActivity(new Intent(this, JobsActivity.class)));
        findViewById(R.id.kpiReportsCard).setOnClickListener(
                v -> startActivity(new Intent(this, ReportsActivity.class)));
        findViewById(R.id.kpiActiveJobsCard).setOnClickListener(
                v -> startActivity(new Intent(this, JobsActivity.class).putExtra(JobsActivity.SHOW_APPROVED, true)));

        findViewById(R.id.addCategoryButton).setOnClickListener(
                v -> showAddCategoryDialog());
        findViewById(R.id.timeRecordsButton).setOnClickListener(
                v -> startActivity(new Intent(this, TimeRecordsActivity.class)));
        findViewById(R.id.payrollButton).setOnClickListener(
                v -> startActivity(new Intent(this, PayrollActivity.class)));
    }

    private void bindEmployerButtons() {
        findViewById(R.id.composeJob).setOnClickListener(v ->
                startActivity(new Intent(this,EmployerJobsActivity.class).putExtra("compose",true)));
        findViewById(R.id.newShift).setOnClickListener(v ->
                startActivity(new Intent(this,EmployerShiftsActivity.class).putExtra("compose",true)));
        View.OnClickListener pending = v -> startActivity(
                new Intent(this,EmployerApplicationsActivity.class).putExtra("pending",true));
        findViewById(R.id.reviewApplicants).setOnClickListener(pending);
        findViewById(R.id.employerCompanyCard).setOnClickListener(
                v -> startActivity(new Intent(this, EmployerProfileActivity.class)));
        findViewById(R.id.kpiEmpJobsCard).setOnClickListener(
                v -> startActivity(new Intent(this, EmployerJobsActivity.class)));
        findViewById(R.id.kpiEmpShiftsCard).setOnClickListener(
                v -> startActivity(new Intent(this, EmployerShiftsActivity.class)));
        findViewById(R.id.kpiEmpPendingAppsCard).setOnClickListener(pending);
    }

    private void finished(boolean ok) {
        if (!ok) {
            failed=true;
            dashboardStats.setVisibility(View.VISIBLE);
            dashboardStats.setText("Thiếu dữ liệu · Chạm để thử lại");
            dashboardStats.setOnClickListener(v -> loadOverview());
        }
        if (--waiting==0) {
            findViewById(R.id.overviewProgress).setVisibility(View.INVISIBLE);
            findViewById(R.id.refreshDashboardButton).setEnabled(true);
        }
    }

    private void loadOverview() {
        cancelActiveCalls();
        lastLoad=android.os.SystemClock.elapsedRealtime();
        revision=session.changes.get();
        waiting=session.isAdmin()?1:4;
        failed=false;
        dashboardStats.setVisibility(View.GONE);
        findViewById(R.id.refreshDashboardButton).setEnabled(false);
        findViewById(R.id.overviewProgress).setVisibility(View.VISIBLE);
        if (session.isAdmin()) {
            activeCall = session.api.getAdminDashboard();
            activeCall.enqueue(new Callback<>() {
                @Override
                public void onResponse(@NonNull Call<JsonObject> call, @NonNull Response<JsonObject> response) {
                    if (call.isCanceled() || response.code() == 401) return;
                    finished(response.isSuccessful() && response.body()!=null);
                    if (!response.isSuccessful() || response.body() == null) {
                        dashboardStats.setVisibility(View.VISIBLE);
                        dashboardStats.setText(ApiClient.extractError(response));
                        return;
                    }
                    JsonObject d = response.body();
                    statPendingEmployers.setText(String.valueOf(getInt(d, "pendingEmployers")));
                    int pending = getInt(d, "pendingJobs");
                    int approved = getInt(d, "activeJobs");
                    statPendingJobs.setText(String.valueOf(pending));
                    int companies=getInt(d,"pendingEmployers");
                    int reports=getInt(d,"openReports");
                    int total=companies+reports+pending;
                    statOpenReports.setText(String.valueOf(reports));
                    statActiveJobs.setText(String.valueOf(approved));
                    TextView title=findViewById(R.id.queueTitle);
                    TextView action=findViewById(R.id.queueAction);
                    title.setText(total==0?"Đã xử lý hết":total+" mục đang chờ");
                    action.setText(reports>0?"Xem báo cáo vi phạm  →":companies>0?"Duyệt công ty  →":
                            pending>0?"Duyệt tin  →":"Xem thống kê  →");
                    Class<?> target=reports>0?ReportsActivity.class:companies>0?EmployersActivity.class:
                            pending>0?JobsActivity.class:AnalyticsActivity.class;
                    findViewById(R.id.queueCard).setOnClickListener(v -> startActivity(new Intent(DashboardActivity.this,target)));
                }

                @Override
                public void onFailure(@NonNull Call<JsonObject> call, @NonNull Throwable t) {
                    if (call.isCanceled()) return;
                    finished(false);
                    Log.w(TAG, "Dashboard load failed", t);
                    dashboardStats.setVisibility(View.VISIBLE);
                    dashboardStats.setText("Không thể tải số liệu. Kiểm tra kết nối mạng và nhấn Làm mới.");
                }
            });
        } else {
            activeCall = session.api.getEmployerProfile();
            activeCall.enqueue(new Callback<>() {
                @Override
                public void onResponse(@NonNull Call<JsonObject> call, @NonNull Response<JsonObject> response) {
                    if (call.isCanceled() || response.code() == 401) return;
                    finished(response.isSuccessful() && response.body()!=null);
                    if (!response.isSuccessful() || response.body() == null) {
                        dashboardStats.setVisibility(View.VISIBLE);
                        dashboardStats.setText(ApiClient.extractError(response));
                        return;
                    }
                    JsonObject p = response.body();
                    String company = getStr(p, "companyName");
                    String status = getStr(p, "status");
                    boolean verified = p.has("verified") && !p.get("verified").isJsonNull()
                            && p.get("verified").getAsBoolean();
                    String rejectionReason = getStr(p, "rejectionReason");

                    employerCompanyName.setText(company.isEmpty() ? "(Chưa cập nhật tên công ty)" : company);
                    AppUi.showStatus(employerStatusBadge, status);
                    employerVerifiedText.setVisibility("CHO_DUYET".equals(status) && !verified ? View.GONE : View.VISIBLE);
                    employerVerifiedText.setText(verified ? "Đã xác minh" : "Chưa xác minh");
                    if (!rejectionReason.isEmpty()) {
                        employerRejectionText.setVisibility(View.VISIBLE);
                        employerRejectionText.setText("Lý do từ chối: " + rejectionReason);
                    } else {
                        employerRejectionText.setVisibility(View.GONE);
                    }
                }

                @Override
                public void onFailure(@NonNull Call<JsonObject> call, @NonNull Throwable t) {
                    if (call.isCanceled()) return;
                    finished(false);
                    Log.w(TAG, "Employer overview failed", t);
                    dashboardStats.setVisibility(View.VISIBLE);
                    dashboardStats.setText("Không thể tải thông tin doanh nghiệp. Kiểm tra mạng và thử lại.");
                }
            });

            empJobsCall = session.api.getMyJobs();
            empJobsCall.enqueue(new Callback<>() {
                @Override
                public void onResponse(@NonNull Call<JsonArray> call, @NonNull Response<JsonArray> response) {
                    if (call.isCanceled()) return;
                    finished(response.isSuccessful() && response.body()!=null);
                    if (response.isSuccessful() && response.body() != null) {
                        statEmpJobs.setText(String.valueOf(response.body().size()));
                    }
                }

                @Override
                public void onFailure(@NonNull Call<JsonArray> call, @NonNull Throwable t) {
                    if (!call.isCanceled()) finished(false);
                }
            });

            empShiftsCall = session.api.getEmployerShifts();
            empShiftsCall.enqueue(new Callback<>() {
                @Override
                public void onResponse(@NonNull Call<JsonArray> call, @NonNull Response<JsonArray> response) {
                    if (call.isCanceled()) return;
                    finished(response.isSuccessful() && response.body()!=null);
                    if (response.isSuccessful() && response.body() != null) {
                        statEmpShifts.setText(String.valueOf(response.body().size()));
                    }
                }

                @Override
                public void onFailure(@NonNull Call<JsonArray> call, @NonNull Throwable t) {
                    if (!call.isCanceled()) finished(false);
                }
            });

            empAppsCall = session.api.getEmployerApplications();
            empAppsCall.enqueue(new Callback<>() {
                @Override
                public void onResponse(@NonNull Call<JsonArray> call, @NonNull Response<JsonArray> response) {
                    if (call.isCanceled()) return;
                    finished(response.isSuccessful() && response.body()!=null);
                    if (response.isSuccessful() && response.body() != null) {
                        int pending = 0;
                        for (JsonElement elem : response.body()) {
                            if (elem.isJsonObject()
                                    && "CHO_DUYET".equals(getStr(elem.getAsJsonObject(), "status"))) {
                                pending += 1;
                            }
                        }
                        statEmpPendingApps.setText(String.valueOf(pending));
                        TextView review=findViewById(R.id.reviewApplicants);
                        review.setText(pending>0?"Duyệt "+pending+" đơn ứng tuyển":"Xem ứng viên");
                        boolean hasPending=pending>0;
                        review.setOnClickListener(v -> startActivity(new Intent(DashboardActivity.this,
                                EmployerApplicationsActivity.class).putExtra("pending",hasPending)));
                    }
                }

                @Override
                public void onFailure(@NonNull Call<JsonArray> call, @NonNull Throwable t) {
                    if (!call.isCanceled()) finished(false);
                }
            });
        }
    }

    private void showAddCategoryDialog() {
        int pad = Math.round(16 * getResources().getDisplayMetrics().density);
        LinearLayout box = new LinearLayout(this);
        box.setPadding(pad, pad / 2, pad, 0);
        EditText input = AppUi.addField(box, "Tên nhóm việc (VD: Pha chế)");

        AlertDialog dialog = new MaterialAlertDialogBuilder(this)
                .setTitle("Thêm nhóm việc")
                .setView(box)
                .setNegativeButton("Hủy", null)
                .setPositiveButton("Tạo", null)
                .create();

        dialog.setOnShowListener(d -> {
            Button btn = dialog.getButton(AlertDialog.BUTTON_POSITIVE);
            btn.setOnClickListener(v -> {
                String name = input.getText().toString().trim();
                if (name.length()>100) {
                    input.setError("Tối đa 100 ký tự");
                    return;
                }
                if (name.isEmpty()) {
                    input.setError("Vui lòng nhập tên nhóm việc");
                    return;
                }
                btn.setEnabled(false);
                JsonObject body = new JsonObject();
                body.addProperty("name", name);
                session.api.createCategory(body).enqueue(new Callback<>() {
                    @Override
                    public void onResponse(@NonNull Call<JsonObject> call, @NonNull Response<JsonObject> response) {
                        btn.setEnabled(true);
                        if (response.code() == 401) {
                            dialog.dismiss();
                            return;
                        }
                        if (!response.isSuccessful()) {
                            Toast.makeText(DashboardActivity.this, ApiClient.extractError(response), Toast.LENGTH_LONG).show();
                            return;
                        }
                        dialog.dismiss();
                        Toast.makeText(DashboardActivity.this, "Đã thêm nhóm việc: " + name, Toast.LENGTH_SHORT).show();
                    }

                    @Override
                    public void onFailure(@NonNull Call<JsonObject> call, @NonNull Throwable t) {
                        btn.setEnabled(true);
                        Toast.makeText(DashboardActivity.this, "Lỗi kết nối mạng.", Toast.LENGTH_SHORT).show();
                    }
                });
            });
        });
        dialog.show();
    }

    private void confirmLogout() {
        new MaterialAlertDialogBuilder(this)
                .setTitle("Đăng xuất")
                .setMessage("Bạn có chắc chắn muốn đăng xuất?")
                .setNegativeButton("Hủy", null)
                .setPositiveButton("Đăng xuất", (dialog, which) -> {
                    session.end(Session.LOGGED_OUT);
                })
                .show();
    }

    private static int getInt(JsonObject obj, String key) {
        if (obj.has(key) && !obj.get(key).isJsonNull()) {
            try {
                return obj.get(key).getAsInt();
            } catch (Exception ignored) {
            }
        }
        return 0;
    }

    private static String getStr(JsonObject obj, String key) {
        if (obj.has(key) && !obj.get(key).isJsonNull()) {
            return obj.get(key).getAsString();
        }
        return "";
    }
}
