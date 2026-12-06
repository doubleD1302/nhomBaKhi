package com.nhomxx.parttime;

import android.os.Bundle;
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
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        titleView.setText("Hồ sơ ứng viên");
        loadItems();
    }

    @Override
    protected void loadItems() {
        showLoading();
        Call<JsonArray> call = ApiClient.getService(this).getEmployerApplications();
        trackCall(call);
        call.enqueue(new Callback<>() {
            @Override
            public void onResponse(@NonNull Call<JsonArray> call, @NonNull Response<JsonArray> response) {
                if (response.code() == 401) {
                    ApiClient.handleUnauthorized(EmployerApplicationsActivity.this);
                    return;
                }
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

                    String title = studentName + " · " + jobTitle;
                    StringBuilder sub = new StringBuilder();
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
                    sub.append("\nTrạng thái: ").append(status);

                    List<ReviewAdapter.ActionSpec> actions = new ArrayList<>();
                    if ("CHO_DUYET".equals(status)) {
                        actions.add(new ReviewAdapter.ActionSpec("Chấp nhận", 0xFF0F766E, () ->
                                showConfirmDialog("Chấp nhận ứng viên",
                                        "Duyệt hồ sơ của " + studentName + " cho vị trí \"" + jobTitle + "\"?",
                                        "Chấp nhận", () -> submitDecision(id, "DA_DUYET"))));
                        actions.add(new ReviewAdapter.ActionSpec("Từ chối", 0xFFB42318, () ->
                                showConfirmDialog("Từ chối ứng viên",
                                        "Từ chối hồ sơ của " + studentName + "?",
                                        "Từ chối", () -> submitDecision(id, "TU_CHOI"))));
                    }

                    rows.add(new ReviewAdapter.ReviewRow(id, title, sub.toString(), actions));
                }
                showRows(rows);
            }

            @Override
            public void onFailure(@NonNull Call<JsonArray> call, @NonNull Throwable t) {
                if (call.isCanceled()) return;
                Log.w(TAG, "Load employer applications failed", t);
                showError("Không thể tải danh sách ứng viên.");
            }
        });
    }

    private void submitDecision(int id, String decision) {
        JsonObject body = new JsonObject();
        body.addProperty("decision", decision);
        ApiClient.getService(this).reviewEmployerApplication(id, body).enqueue(new Callback<>() {
            @Override
            public void onResponse(@NonNull Call<JsonObject> call, @NonNull Response<JsonObject> response) {
                if (response.code() == 401) {
                    ApiClient.handleUnauthorized(EmployerApplicationsActivity.this);
                    return;
                }
                if (!response.isSuccessful()) {
                    showToast(ApiClient.extractError(response));
                    return;
                }
                showToast("Đã cập nhật trạng thái ứng tuyển.");
                loadItems();
            }

            @Override
            public void onFailure(@NonNull Call<JsonObject> call, @NonNull Throwable t) {
                showToast("Không thể kết nối máy chủ.");
            }
        });
    }
}
