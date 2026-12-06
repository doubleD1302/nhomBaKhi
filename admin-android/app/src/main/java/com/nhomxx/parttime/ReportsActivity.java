package com.nhomxx.parttime;

import android.os.Bundle;
import android.util.Log;

import androidx.annotation.NonNull;

import com.google.android.material.button.MaterialButton;
import com.google.gson.JsonArray;
import com.google.gson.JsonElement;
import com.google.gson.JsonObject;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

import retrofit2.Call;
import retrofit2.Callback;
import retrofit2.Response;

public class ReportsActivity extends ReviewActivity {
    private static final String TAG = "NHOMXX_Reports";

    private String currentStatus = "CHO_XU_LY";
    private final Map<String, MaterialButton> filterButtons = new LinkedHashMap<>();

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        titleView.setText("Xử lý báo cáo lừa đảo");

        String[][] statuses = {
                {"CHO_XU_LY", "Chờ xử lý"},
                {"CONFIRMED", "Xác nhận vi phạm"},
                {"DISMISSED", "Bác bỏ"}
        };
        for (String[] pair : statuses) {
            String code = pair[0];
            MaterialButton btn = addFilterChip(pair[1], code.equals(currentStatus), v -> {
                currentStatus = code;
                updateFilterStyles();
                loadItems();
            });
            filterButtons.put(code, btn);
        }

        loadItems();
    }

    private void updateFilterStyles() {
        for (Map.Entry<String, MaterialButton> entry : filterButtons.entrySet()) {
            styleFilterButton(entry.getValue(), entry.getKey().equals(currentStatus));
        }
    }

    @Override
    protected void loadItems() {
        showLoading();
        Call<JsonObject> call = ApiClient.getService(this).getAdminReports(currentStatus);
        trackCall(call);
        call.enqueue(new Callback<>() {
            @Override
            public void onResponse(@NonNull Call<JsonObject> call, @NonNull Response<JsonObject> response) {
                if (response.code() == 401) {
                    ApiClient.handleUnauthorized(ReportsActivity.this);
                    return;
                }
                if (!response.isSuccessful() || response.body() == null) {
                    showError(ApiClient.extractError(response));
                    return;
                }
                JsonArray arr = response.body().has("reports") && response.body().get("reports").isJsonArray()
                        ? response.body().getAsJsonArray("reports")
                        : new JsonArray();

                List<ReviewAdapter.ReviewRow> rows = new ArrayList<>();
                for (JsonElement elem : arr) {
                    if (!elem.isJsonObject()) continue;
                    JsonObject obj = elem.getAsJsonObject();
                    int id = numInt(obj, "id");
                    String title = "Tin #" + numInt(obj, "jobId") + " · " + str(obj, "title");

                    StringBuilder sub = new StringBuilder();
                    sub.append("Người báo cáo: ").append(str(obj, "reporter"));
                    sub.append("\nNội dung: ").append(str(obj, "description"));
                    String evidence = str(obj, "evidenceUrl");
                    if (!evidence.isEmpty()) sub.append("\nBằng chứng: ").append(evidence);
                    sub.append("\nTrạng thái: ").append(str(obj, "status"));

                    List<ReviewAdapter.ActionSpec> actions = new ArrayList<>();
                    if ("CHO_XU_LY".equals(currentStatus)) {
                        actions.add(new ReviewAdapter.ActionSpec("Xác nhận vi phạm", 0xFFB42318, () ->
                                showReasonDialog("Kết luận vi phạm", "Nhập kết luận xử lý...",
                                        "Xác nhận", conclusion -> submitReview(id, "CONFIRMED", conclusion))));
                        actions.add(new ReviewAdapter.ActionSpec("Bác bỏ", 0xFF475569, () ->
                                showReasonDialog("Bác bỏ báo cáo", "Nhập kết luận kiểm tra...",
                                        "Bác bỏ", conclusion -> submitReview(id, "DISMISSED", conclusion))));
                    }

                    rows.add(new ReviewAdapter.ReviewRow(id, title, sub.toString(), actions));
                }
                showRows(rows);
            }

            @Override
            public void onFailure(@NonNull Call<JsonObject> call, @NonNull Throwable t) {
                if (call.isCanceled()) return;
                Log.w(TAG, "Load reports failed", t);
                showError("Không thể tải danh sách báo cáo.");
            }
        });
    }

    private void submitReview(int id, String decision, String conclusion) {
        JsonObject body = new JsonObject();
        body.addProperty("decision", decision);
        body.addProperty("conclusion", conclusion);
        ApiClient.getService(this).reviewReport(id, body).enqueue(new Callback<>() {
            @Override
            public void onResponse(@NonNull Call<JsonObject> call, @NonNull Response<JsonObject> response) {
                if (response.code() == 401) {
                    ApiClient.handleUnauthorized(ReportsActivity.this);
                    return;
                }
                if (!response.isSuccessful()) {
                    showToast(ApiClient.extractError(response));
                    return;
                }
                showToast("Đã lưu kết luận báo cáo.");
                loadItems();
            }

            @Override
            public void onFailure(@NonNull Call<JsonObject> call, @NonNull Throwable t) {
                showToast("Không thể kết nối máy chủ.");
            }
        });
    }
}
