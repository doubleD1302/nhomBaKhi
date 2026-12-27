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

public class JobsActivity extends ReviewActivity {
    private static final String TAG = "NHOMXX_Jobs";

    static final String SHOW_APPROVED = "showApproved";
    private String currentStatus = "CHO_DUYET";
    private final Map<String, MaterialButton> filterButtons = new LinkedHashMap<>();

    @Override
    protected void onReady(Bundle savedInstanceState) {
        super.onReady(savedInstanceState);
        if (getIntent().getBooleanExtra(SHOW_APPROVED, false)) currentStatus = "DA_DUYET";
        titleView.setText("Duyệt tin");

        String[][] statuses = {
                {"CHO_DUYET", "Chờ duyệt"},
                {"DA_DUYET", "Đã duyệt"},
                {"TU_CHOI", "Từ chối"},
                {"DA_GO", "Đã gỡ"}
        };
        for (String[] pair : statuses) {
            String code = pair[0];
            MaterialButton btn = addFilterChip(pair[1], code.equals(currentStatus), v -> {
                if (code.equals(currentStatus)) return;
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
        Call<JsonObject> call = session.api.getAdminJobs(currentStatus);
        trackCall(call);
        call.enqueue(new Callback<>() {
            @Override
            public void onResponse(@NonNull Call<JsonObject> call, @NonNull Response<JsonObject> response) {
                if (call.isCanceled() || isDestroyed() || isFinishing() || response.code() == 401) return;
                if (!response.isSuccessful() || response.body() == null) {
                    showError(ApiClient.extractError(response));
                    return;
                }
                JsonArray arr = response.body().has("jobs") && response.body().get("jobs").isJsonArray()
                        ? response.body().getAsJsonArray("jobs")
                        : new JsonArray();

                List<ReviewAdapter.ReviewRow> rows = new ArrayList<>();
                for (JsonElement elem : arr) {
                    if (!elem.isJsonObject()) continue;
                    JsonObject obj = elem.getAsJsonObject();
                    int id = numInt(obj, "id");
                    String title = str(obj, "title");

                    StringBuilder sub = new StringBuilder();
                    sub.append(str(obj, "company")).append(" · ")
                            .append(formatVnd(numInt(obj, "hourlyWage"))).append("/giờ");
                    sub.append("\nĐịa điểm: ").append(str(obj, "location"));
                    String desc = str(obj, "description");
                    if (!desc.isEmpty()) sub.append("\nMô tả: ").append(desc);
                    String reason = str(obj, "rejectionReason");
                    if (!reason.isEmpty()) sub.append("\nLý do từ chối/gỡ: ").append(reason);

                    List<ReviewAdapter.ActionSpec> actions = new ArrayList<>();
                    String flag = str(obj, "flagReason");
                    if (!flag.isEmpty()) {
                        sub.append("\nĐã gắn cờ · ").append(flag);
                        actions.add(new ReviewAdapter.ActionSpec("Bỏ cờ", false, () -> submitReview(id, "UNFLAG", "")));
                    } else {
                        actions.add(new ReviewAdapter.ActionSpec("Gắn cờ", false, () ->
                                showReasonDialog("Gắn cờ để kiểm tra", "Lý do cần kiểm tra", "Gắn cờ",
                                        why -> submitReview(id, "FLAG", why))));
                    }
                    if (!"DA_DUYET".equals(currentStatus)) {
                        actions.add(new ReviewAdapter.ActionSpec("Duyệt", false, () ->
                                showConfirmDialog("Duyệt tin tuyển dụng",
                                        "Đã kiểm tra lương, phí tuyển dụng và yêu cầu giấy tờ? Công khai tin \"" + title + "\"?",
                                        "Duyệt", () -> submitReview(id, "APPROVE", ""))));
                    }
                    if ("CHO_DUYET".equals(currentStatus)) {
                        actions.add(new ReviewAdapter.ActionSpec("Từ chối", true, () ->
                                showReasonDialog("Từ chối tin tuyển dụng", "Nhập lý do từ chối...",
                                        "Từ chối", reasonText -> submitReview(id, "REJECT", reasonText))));
                    }
                    if (!"DA_GO".equals(currentStatus)) {
                        actions.add(new ReviewAdapter.ActionSpec("Gỡ tin", true, () ->
                                showReasonDialog("Gỡ tin vi phạm", "Nhập lý do gỡ tin...",
                                        "Gỡ tin", reasonText -> submitReview(id, "REMOVE", reasonText))));
                    }

                    rows.add(new ReviewAdapter.ReviewRow(id, title, sub.toString(), str(obj, "status"), actions));
                }
                showRows(rows);
            }

            @Override
            public void onFailure(@NonNull Call<JsonObject> call, @NonNull Throwable t) {
                if (call.isCanceled()) return;
                Log.w(TAG, "Load jobs failed", t);
                showError("Không thể tải danh sách tin tuyển dụng. Kiểm tra mạng.");
            }
        });
    }

    private boolean submitting;
    private void submitReview(int id, String decision, String reason) {
        if (submitting) return;
        submitting=true;
        JsonObject body = new JsonObject();
        body.addProperty("decision", decision);
        if (!reason.isEmpty()) {
            body.addProperty("reason", reason);
        }
        if ("UNFLAG".equals(decision)) body.addProperty("reason", (String) null);
        Call<JsonObject> action = decision.endsWith("FLAG") ? session.api.flagJob(id, body)
                : session.api.reviewJob(id, body);
        action.enqueue(new Callback<>() {
            @Override
            public void onResponse(@NonNull Call<JsonObject> call, @NonNull Response<JsonObject> response) {
                submitting=false;
                if (call.isCanceled() || isDestroyed() || isFinishing() || response.code() == 401) return;
                if (!response.isSuccessful()) {
                    showToast(ApiClient.extractError(response));
                    return;
                }
                showToast("Đã cập nhật trạng thái tin tuyển dụng.");
                loadItems();
            }

            @Override
            public void onFailure(@NonNull Call<JsonObject> call, @NonNull Throwable t) {
                submitting=false;
                showToast("Không thể kết nối máy chủ.");
            }
        });
    }
}
