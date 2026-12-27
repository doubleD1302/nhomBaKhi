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

public class EmployersActivity extends ReviewActivity {
    private static final String TAG = "NHOMXX_Employers";

    private String currentStatus = "CHO_DUYET";
    private final Map<String, MaterialButton> filterButtons = new LinkedHashMap<>();

    @Override
    protected void onReady(Bundle savedInstanceState) {
        super.onReady(savedInstanceState);
        titleView.setText("Duyệt công ty");

        String[][] statuses = {
                {"CHO_DUYET", "Chờ duyệt"},
                {"DA_DUYET", "Đã duyệt"},
                {"TU_CHOI", "Từ chối"},
                {"BI_KHOA", "Bị khóa"}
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
        Call<JsonObject> call = session.api.getAdminEmployers(currentStatus);
        trackCall(call);
        call.enqueue(new Callback<>() {
            @Override
            public void onResponse(@NonNull Call<JsonObject> call, @NonNull Response<JsonObject> response) {
                if (call.isCanceled() || isDestroyed() || isFinishing() || response.code() == 401) return;
                if (!response.isSuccessful() || response.body() == null) {
                    showError(ApiClient.extractError(response));
                    return;
                }
                JsonArray arr = response.body().has("employers") && response.body().get("employers").isJsonArray()
                        ? response.body().getAsJsonArray("employers")
                        : new JsonArray();

                List<ReviewAdapter.ReviewRow> rows = new ArrayList<>();
                for (JsonElement elem : arr) {
                    if (!elem.isJsonObject()) continue;
                    JsonObject obj = elem.getAsJsonObject();
                    int id = numInt(obj, "id");
                    String company = str(obj, "companyName");
                    String title = company.isEmpty() ? ("NTD #" + id + " (Chưa điền tên công ty)") : company;

                    StringBuilder sub = new StringBuilder();
                    sub.append("MST: ").append(str(obj, "taxCode"));
                    sub.append("\nĐịa chỉ: ").append(str(obj, "address"));
                    sub.append("\nLiên hệ: ").append(str(obj, "contactName"))
                            .append(" · ").append(str(obj, "email"));
                    String phone = str(obj, "phone");
                    if (!phone.isEmpty()) sub.append(" · ").append(phone);
                    String licenseUrl = str(obj, "licenseUrl");
                    if (!licenseUrl.isEmpty()) sub.append("\nGiấy phép: ").append(licenseUrl);
                    String reason = str(obj, "rejectionReason");
                    if (!reason.isEmpty()) sub.append("\nLý do: ").append(reason);

                    List<ReviewAdapter.ActionSpec> actions = new ArrayList<>();
                    boolean complete=!company.trim().isEmpty() && !str(obj,"taxCode").trim().isEmpty()
                            && !str(obj,"address").trim().isEmpty() && AppUi.validLicense(licenseUrl);
                    if (!complete && "CHO_DUYET".equals(currentStatus)) sub.append("\nHồ sơ chưa đủ điều kiện xác minh.");
                    if (complete && !"DA_DUYET".equals(currentStatus) && !"BI_KHOA".equals(currentStatus)) {
                        actions.add(new ReviewAdapter.ActionSpec("Duyệt", false, () ->
                                showConfirmDialog("Duyệt nhà tuyển dụng",
                                        "Xác nhận duyệt và xác minh \"" + title + "\"?",
                                        "Duyệt", () -> submitReview(id, "APPROVE", ""))));
                    }
                    if ("CHO_DUYET".equals(currentStatus)) {
                        actions.add(new ReviewAdapter.ActionSpec("Từ chối", true, () ->
                                showReasonDialog("Từ chối hồ sơ NTD", "Nhập lý do từ chối...",
                                        "Xác nhận từ chối", reasonText -> submitReview(id, "REJECT", reasonText))));
                    }
                    if (!"BI_KHOA".equals(currentStatus)) {
                        actions.add(new ReviewAdapter.ActionSpec("Khóa tài khoản", true, () ->
                                showReasonDialog("Khóa tài khoản NTD", "Nhập lý do khóa tài khoản...",
                                        "Khóa tài khoản", reasonText -> submitReview(id, "BLOCK", reasonText))));
                    }

                    rows.add(new ReviewAdapter.ReviewRow(id, title, sub.toString(), str(obj, "status"), actions));
                }
                showRows(rows);
            }

            @Override
            public void onFailure(@NonNull Call<JsonObject> call, @NonNull Throwable t) {
                if (call.isCanceled()) return;
                Log.w(TAG, "Load employers failed", t);
                showError("Không thể tải danh sách nhà tuyển dụng. Kiểm tra mạng.");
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
        session.api.reviewEmployer(id, body).enqueue(new Callback<>() {
            @Override
            public void onResponse(@NonNull Call<JsonObject> call, @NonNull Response<JsonObject> response) {
                submitting=false;
                if (call.isCanceled() || isDestroyed() || isFinishing() || response.code() == 401) return;
                if (!response.isSuccessful()) {
                    showToast(ApiClient.extractError(response));
                    return;
                }
                showToast("Đã cập nhật hồ sơ nhà tuyển dụng.");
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
