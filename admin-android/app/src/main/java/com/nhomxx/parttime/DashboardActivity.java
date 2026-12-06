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
import androidx.appcompat.app.AlertDialog;
import androidx.appcompat.app.AppCompatActivity;

import com.google.gson.JsonArray;
import com.google.gson.JsonElement;
import com.google.gson.JsonObject;

import retrofit2.Call;
import retrofit2.Callback;
import retrofit2.Response;

public class DashboardActivity extends AppCompatActivity {
    private static final String TAG = "NHOMXX_Dashboard";

    private Session session;
    private TextView dashboardRoleBadge;
    private TextView dashboardHeading;
    private TextView dashboardStats;
    private LinearLayout adminStatsGrid;
    private TextView statPendingEmployers;
    private TextView statPendingJobs;
    private TextView statOpenReports;
    private TextView statActiveJobs;
    private LinearLayout employerStatsBlock;
    private TextView employerCompanyName;
    private TextView employerStatusBadge;
    private TextView employerVerifiedText;
    private TextView employerRejectionText;
    private TextView statEmpJobs;
    private TextView statEmpShifts;
    private TextView statEmpPendingApps;
    private LinearLayout adminSection;
    private LinearLayout employerSection;
    private Call<JsonObject> activeCall;
    private Call<JsonArray> empJobsCall;
    private Call<JsonArray> empShiftsCall;
    private Call<JsonArray> empAppsCall;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        session = new Session(this);
        if (!session.isLoggedIn()) {
            startActivity(new Intent(this, MainActivity.class));
            finish();
            return;
        }

        setContentView(R.layout.activity_dashboard);

        dashboardRoleBadge = findViewById(R.id.dashboardRoleBadge);
        dashboardHeading = findViewById(R.id.dashboardHeading);
        dashboardStats = findViewById(R.id.dashboardStats);
        adminStatsGrid = findViewById(R.id.adminStatsGrid);
        statPendingEmployers = findViewById(R.id.statPendingEmployers);
        statPendingJobs = findViewById(R.id.statPendingJobs);
        statOpenReports = findViewById(R.id.statOpenReports);
        statActiveJobs = findViewById(R.id.statActiveJobs);
        employerStatsBlock = findViewById(R.id.employerStatsBlock);
        employerCompanyName = findViewById(R.id.employerCompanyName);
        employerStatusBadge = findViewById(R.id.employerStatusBadge);
        employerVerifiedText = findViewById(R.id.employerVerifiedText);
        employerRejectionText = findViewById(R.id.employerRejectionText);
        statEmpJobs = findViewById(R.id.statEmpJobs);
        statEmpShifts = findViewById(R.id.statEmpShifts);
        statEmpPendingApps = findViewById(R.id.statEmpPendingApps);
        adminSection = findViewById(R.id.adminSection);
        employerSection = findViewById(R.id.employerSection);

        Button refreshButton = findViewById(R.id.refreshDashboardButton);
        Button logoutButton = findViewById(R.id.logoutButton);

        refreshButton.setOnClickListener(v -> loadOverview());
        logoutButton.setOnClickListener(v -> confirmLogout());

        if (session.isAdmin()) {
            dashboardRoleBadge.setText("NHOMXX · QUẢN TRỊ VIÊN");
            dashboardHeading.setText(session.getFullName().isEmpty()
                    ? "Trung tâm quản trị"
                    : "Xin chào, " + session.getFullName());
            adminStatsGrid.setVisibility(View.VISIBLE);
            employerStatsBlock.setVisibility(View.GONE);
            dashboardStats.setVisibility(View.GONE);
            adminSection.setVisibility(View.VISIBLE);
            employerSection.setVisibility(View.GONE);
            bindAdminButtons();
        } else {
            dashboardRoleBadge.setText("NHOMXX · NHÀ TUYỂN DỤNG");
            dashboardHeading.setText(session.getFullName().isEmpty()
                    ? "Cổng nhà tuyển dụng"
                    : "Xin chào, " + session.getFullName());
            adminStatsGrid.setVisibility(View.GONE);
            employerStatsBlock.setVisibility(View.VISIBLE);
            dashboardStats.setVisibility(View.GONE);
            adminSection.setVisibility(View.GONE);
            employerSection.setVisibility(View.VISIBLE);
            bindEmployerButtons();
        }
    }

    @Override
    protected void onResume() {
        super.onResume();
        if (session != null && session.isLoggedIn()) {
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
                v -> startActivity(new Intent(this, JobsActivity.class)));

        findViewById(R.id.employersButton).setOnClickListener(
                v -> startActivity(new Intent(this, EmployersActivity.class)));
        findViewById(R.id.jobsButton).setOnClickListener(
                v -> startActivity(new Intent(this, JobsActivity.class)));
        findViewById(R.id.addCategoryButton).setOnClickListener(
                v -> showAddCategoryDialog());
        findViewById(R.id.reportsButton).setOnClickListener(
                v -> startActivity(new Intent(this, ReportsActivity.class)));
        findViewById(R.id.timeRecordsButton).setOnClickListener(
                v -> startActivity(new Intent(this, TimeRecordsActivity.class)));
        findViewById(R.id.payrollButton).setOnClickListener(
                v -> startActivity(new Intent(this, PayrollActivity.class)));
        findViewById(R.id.analyticsButton).setOnClickListener(
                v -> startActivity(new Intent(this, AnalyticsActivity.class)));
    }

    private void bindEmployerButtons() {
        findViewById(R.id.employerCompanyCard).setOnClickListener(
                v -> startActivity(new Intent(this, EmployerProfileActivity.class)));
        findViewById(R.id.kpiEmpJobsCard).setOnClickListener(
                v -> startActivity(new Intent(this, EmployerJobsActivity.class)));
        findViewById(R.id.kpiEmpShiftsCard).setOnClickListener(
                v -> startActivity(new Intent(this, EmployerShiftsActivity.class)));
        findViewById(R.id.kpiEmpPendingAppsCard).setOnClickListener(
                v -> startActivity(new Intent(this, EmployerApplicationsActivity.class)));

        findViewById(R.id.employerProfileButton).setOnClickListener(
                v -> startActivity(new Intent(this, EmployerProfileActivity.class)));
        findViewById(R.id.employerJobsButton).setOnClickListener(
                v -> startActivity(new Intent(this, EmployerJobsActivity.class)));
        findViewById(R.id.employerShiftsButton).setOnClickListener(
                v -> startActivity(new Intent(this, EmployerShiftsActivity.class)));
        findViewById(R.id.employerApplicationsButton).setOnClickListener(
                v -> startActivity(new Intent(this, EmployerApplicationsActivity.class)));
    }

    private void loadOverview() {
        cancelActiveCalls();
        dashboardStats.setText("Đang tải số liệu...");
        if (session.isAdmin()) {
            activeCall = ApiClient.getService(this).getAdminDashboard();
            activeCall.enqueue(new Callback<>() {
                @Override
                public void onResponse(@NonNull Call<JsonObject> call, @NonNull Response<JsonObject> response) {
                    if (response.code() == 401) {
                        ApiClient.handleUnauthorized(DashboardActivity.this);
                        return;
                    }
                    if (!response.isSuccessful() || response.body() == null) {
                        dashboardStats.setVisibility(View.VISIBLE);
                        dashboardStats.setText(ApiClient.extractError(response));
                        return;
                    }
                    JsonObject d = response.body();
                    statPendingEmployers.setText(String.valueOf(getInt(d, "pendingEmployers")));
                    statPendingJobs.setText(String.valueOf(getInt(d, "pendingJobs")));
                    statOpenReports.setText(String.valueOf(getInt(d, "openReports")));
                    statActiveJobs.setText(String.valueOf(getInt(d, "activeJobs")));
                    dashboardStats.setVisibility(View.GONE);
                }

                @Override
                public void onFailure(@NonNull Call<JsonObject> call, @NonNull Throwable t) {
                    if (call.isCanceled()) return;
                    Log.w(TAG, "Dashboard load failed", t);
                    dashboardStats.setVisibility(View.VISIBLE);
                    dashboardStats.setText("Không thể tải số liệu. Kiểm tra kết nối mạng và nhấn Làm mới.");
                }
            });
        } else {
            activeCall = ApiClient.getService(this).getEmployerProfile();
            activeCall.enqueue(new Callback<>() {
                @Override
                public void onResponse(@NonNull Call<JsonObject> call, @NonNull Response<JsonObject> response) {
                    if (response.code() == 401) {
                        ApiClient.handleUnauthorized(DashboardActivity.this);
                        return;
                    }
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
                    employerStatusBadge.setText(status.isEmpty() ? "CHO_DUYET" : status);
                    if ("DA_DUYET".equals(status)) {
                        employerStatusBadge.setBackgroundResource(R.drawable.badge_teal);
                        employerStatusBadge.setTextColor(0xFF0F766E);
                    } else {
                        employerStatusBadge.setBackgroundResource(R.drawable.badge_amber);
                        employerStatusBadge.setTextColor(0xFF92400E);
                    }
                    employerVerifiedText.setText(verified ? "Đã xác minh · Được đăng tin" : "Chưa xác minh");
                    if (!rejectionReason.isEmpty()) {
                        employerRejectionText.setVisibility(View.VISIBLE);
                        employerRejectionText.setText("Lý do từ chối: " + rejectionReason);
                    } else {
                        employerRejectionText.setVisibility(View.GONE);
                    }
                    dashboardStats.setVisibility(View.GONE);
                }

                @Override
                public void onFailure(@NonNull Call<JsonObject> call, @NonNull Throwable t) {
                    if (call.isCanceled()) return;
                    Log.w(TAG, "Employer overview failed", t);
                    dashboardStats.setVisibility(View.VISIBLE);
                    dashboardStats.setText("Không thể tải thông tin doanh nghiệp. Kiểm tra mạng và thử lại.");
                }
            });

            empJobsCall = ApiClient.getService(this).getMyJobs();
            empJobsCall.enqueue(new Callback<>() {
                @Override
                public void onResponse(@NonNull Call<JsonArray> call, @NonNull Response<JsonArray> response) {
                    if (response.isSuccessful() && response.body() != null) {
                        statEmpJobs.setText(String.valueOf(response.body().size()));
                    }
                }

                @Override
                public void onFailure(@NonNull Call<JsonArray> call, @NonNull Throwable t) {
                }
            });

            empShiftsCall = ApiClient.getService(this).getEmployerShifts();
            empShiftsCall.enqueue(new Callback<>() {
                @Override
                public void onResponse(@NonNull Call<JsonArray> call, @NonNull Response<JsonArray> response) {
                    if (response.isSuccessful() && response.body() != null) {
                        statEmpShifts.setText(String.valueOf(response.body().size()));
                    }
                }

                @Override
                public void onFailure(@NonNull Call<JsonArray> call, @NonNull Throwable t) {
                }
            });

            empAppsCall = ApiClient.getService(this).getEmployerApplications();
            empAppsCall.enqueue(new Callback<>() {
                @Override
                public void onResponse(@NonNull Call<JsonArray> call, @NonNull Response<JsonArray> response) {
                    if (response.isSuccessful() && response.body() != null) {
                        int pending = 0;
                        for (JsonElement elem : response.body()) {
                            if (elem.isJsonObject()
                                    && "CHO_DUYET".equals(getStr(elem.getAsJsonObject(), "status"))) {
                                pending += 1;
                            }
                        }
                        statEmpPendingApps.setText(String.valueOf(pending));
                    }
                }

                @Override
                public void onFailure(@NonNull Call<JsonArray> call, @NonNull Throwable t) {
                }
            });
        }
    }

    private void showAddCategoryDialog() {
        EditText input = new EditText(this);
        input.setHint("Tên nhóm việc (VD: Pha chế)");
        int pad = Math.round(16 * getResources().getDisplayMetrics().density);
        LinearLayout box = new LinearLayout(this);
        box.setPadding(pad, pad / 2, pad, 0);
        box.addView(input, new LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT));

        AlertDialog dialog = new AlertDialog.Builder(this)
                .setTitle("Thêm nhóm việc")
                .setView(box)
                .setNegativeButton("Hủy", null)
                .setPositiveButton("Tạo", null)
                .create();

        dialog.setOnShowListener(d -> {
            Button btn = dialog.getButton(AlertDialog.BUTTON_POSITIVE);
            btn.setOnClickListener(v -> {
                String name = input.getText().toString().trim();
                if (name.isEmpty()) {
                    input.setError("Vui lòng nhập tên nhóm việc");
                    return;
                }
                btn.setEnabled(false);
                JsonObject body = new JsonObject();
                body.addProperty("name", name);
                ApiClient.getService(this).createCategory(body).enqueue(new Callback<>() {
                    @Override
                    public void onResponse(@NonNull Call<JsonObject> call, @NonNull Response<JsonObject> response) {
                        btn.setEnabled(true);
                        if (response.code() == 401) {
                            dialog.dismiss();
                            ApiClient.handleUnauthorized(DashboardActivity.this);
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
        new AlertDialog.Builder(this)
                .setTitle("Đăng xuất")
                .setMessage("Bạn có chắc chắn muốn đăng xuất?")
                .setNegativeButton("Hủy", null)
                .setPositiveButton("Đăng xuất", (dialog, which) -> {
                    session.clear();
                    Intent intent = new Intent(this, MainActivity.class);
                    intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TASK);
                    startActivity(intent);
                    finish();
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
