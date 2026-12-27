package com.nhomxx.parttime;

import android.os.Bundle;
import android.view.View;
import android.util.Log;

import androidx.annotation.NonNull;

import com.google.gson.JsonArray;
import com.google.gson.JsonElement;
import com.google.gson.JsonObject;

import java.util.ArrayList;
import java.util.List;

import retrofit2.Call;
import retrofit2.Callback;
import retrofit2.Response;

public class EmployerApplicationsActivity extends ReviewActivity {
    private static final String TAG = "NHOMXX_EmployerApps";

    @Override
    protected int itemIcon() {
        return R.drawable.ic_emp_apps;
    }

    @Override
    protected boolean canOpen(Session session) {
        return session.isEmployer();
    }

    @Override
    protected void onReady(Bundle savedInstanceState) {
        super.onReady(savedInstanceState);
        titleView.setText("Ứng viên");
        filter=getIntent().getBooleanExtra("pending",false)?"CHO_DUYET":"";
        for (String[] option : new String[][]{{"CHO_DUYET","Chờ duyệt"},{"","Tất cả"},{"DA_DUYET","Đã nhận"},{"TU_CHOI","Từ chối"}}) {
            String key=option[0];
            addFilterChip(option[1],filter.equals(key),v -> {
                filter=key;
                for (int i=0;i<filterContainer.getChildCount();i++) {
                    View child=filterContainer.getChildAt(i);
                    styleFilterButton((com.google.android.material.button.MaterialButton)child,child==v);
                }
                if (all!=null && progressBar.getVisibility()!=View.VISIBLE) display();
            });
        }
        loadItems();
    }

    @Override
    protected void loadItems() {
        showLoading();
        Call<JsonArray> call = session.api.getEmployerApplications();
        trackCall(call);
        call.enqueue(new Callback<>() {
            @Override
            public void onResponse(@NonNull Call<JsonArray> call, @NonNull Response<JsonArray> response) {
                if (response.code() == 401) return;
                if (!response.isSuccessful() || response.body() == null) {
                    showError(ApiClient.extractError(response));
                    return;
                }
                List<ReviewAdapter.ReviewRow> rows = new ArrayList<>();
                for (JsonElement elem : response.body()) {
                    if (!elem.isJsonObject()) continue;
                    JsonObject obj = elem.getAsJsonObject();
                    int id = numInt(obj, "id");
                    String studentName = str(obj, "studentName");
                    String jobTitle = str(obj, "title");
                    String status = str(obj, "status");

                    String title = studentName;
                    StringBuilder sub = new StringBuilder();
                    sub.append(jobTitle).append("\n");
                    sub.append("Email: ").append(str(obj, "email"));
                    String school = str(obj, "school");
                    String major = str(obj, "major");
                    if (!school.isEmpty() || !major.isEmpty()) {
                        sub.append("\nTrường/Ngành: ").append(school).append(" - ").append(major);
                    }
                    String skills = str(obj, "skills");
                    if (!skills.isEmpty()) {
                        sub.append("\nKỹ năng: ").append(skills);
                    }

                    List<ReviewAdapter.ActionSpec> actions = new ArrayList<>();
                    if ("CHO_DUYET".equals(status)) {
                        actions.add(new ReviewAdapter.ActionSpec("Chấp nhận", false, () ->
                                showConfirmDialog("Chấp nhận ứng viên",
                                        "Duyệt hồ sơ của " + studentName + " cho vị trí \"" + jobTitle + "\"?",
                                        "Chấp nhận", () -> submitDecision(id, "DA_DUYET"))));
                        actions.add(new ReviewAdapter.ActionSpec("Từ chối", true, () ->
                                showConfirmDialog("Từ chối ứng viên",
                                        "Từ chối hồ sơ của " + studentName + "?",
                                        "Từ chối", () -> submitDecision(id, "TU_CHOI"))));
                    }

                    rows.add(new ReviewAdapter.ReviewRow(id, title, sub.toString(), str(obj, "status"), actions));
                }
                all=rows;
                display();
            }

            @Override
            public void onFailure(@NonNull Call<JsonArray> call, @NonNull Throwable t) {
                if (call.isCanceled()) return;
                Log.w(TAG, "Load employer applications failed", t);
                showError("Không thể tải danh sách ứng viên.");
            }
        });
    }

    private String filter;
    private boolean deciding;
    private List<ReviewAdapter.ReviewRow> all;

    private void display() {
        List<ReviewAdapter.ReviewRow> visible=new ArrayList<>();
        for (ReviewAdapter.ReviewRow row:all) if (filter.isEmpty() || filter.equals(row.status)) visible.add(row);
        emptyText.setText(filter.equals("CHO_DUYET")?"Đã xử lý hết đơn":"Chưa có ứng viên");
        showRows(visible);
    }

    private void submitDecision(int id, String decision) {
        if (deciding) return;
        deciding=true;
        JsonObject body = new JsonObject();
        body.addProperty("decision", decision);
        session.api.reviewEmployerApplication(id, body).enqueue(new Callback<>() {
            @Override
            public void onResponse(@NonNull Call<JsonObject> call, @NonNull Response<JsonObject> response) {
                deciding=false;
                if (isDestroyed() || isFinishing() || response.code() == 401) return;
                if (!response.isSuccessful()) {
                    showToast(ApiClient.extractError(response));
                    return;
                }
                showToast("Đã cập nhật trạng thái ứng tuyển.");
                loadItems();
            }

            @Override
            public void onFailure(@NonNull Call<JsonObject> call, @NonNull Throwable t) {
                deciding=false;
                showToast("Không thể kết nối máy chủ.");
            }
        });
    }
}
