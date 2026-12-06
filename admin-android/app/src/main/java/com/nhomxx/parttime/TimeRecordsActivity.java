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

public class TimeRecordsActivity extends ReviewActivity {
    private static final String TAG = "NHOMXX_TimeRecords";

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        titleView.setText("Chấm công cần duyệt");
        loadItems();
    }

    @Override
    protected void loadItems() {
        showLoading();
        Call<JsonObject> call = ApiClient.getService(this).getAdminTimeRecords();
        trackCall(call);
        call.enqueue(new Callback<>() {
            @Override
            public void onResponse(@NonNull Call<JsonObject> call, @NonNull Response<JsonObject> response) {
                if (response.code() == 401) {
                    ApiClient.handleUnauthorized(TimeRecordsActivity.this);
                    return;
                }
                if (!response.isSuccessful() || response.body() == null) {
                    showError(ApiClient.extractError(response));
                    return;
                }
                JsonArray arr = response.body().has("timeRecords") && response.body().get("timeRecords").isJsonArray()
                        ? response.body().getAsJsonArray("timeRecords")
                        : new JsonArray();

                List<ReviewAdapter.ReviewRow> rows = new ArrayList<>();
                for (JsonElement elem : arr) {
                    if (!elem.isJsonObject()) continue;
                    JsonObject obj = elem.getAsJsonObject();
                    int id = numInt(obj, "id");
                    String status = str(obj, "status");
                    String title = str(obj, "studentName") + " · " + str(obj, "title");

                    StringBuilder sub = new StringBuilder();
                    if ("CAN_DUYET_THU_CONG".equals(status)) {
                        sub.append("Cảnh báo: Check-in ngoài bán kính 200m - Cần duyệt thủ công\n");
                    }
                    sub.append("Check-in: ").append(str(obj, "checkInAt"));
                    String checkOut = str(obj, "checkOutAt");
                    sub.append("\nCheck-out: ").append(checkOut.isEmpty() ? "(Chưa check-out)" : checkOut);
                    String hours = str(obj, "hours");
                    sub.append("\nSố giờ: ").append(hours.isEmpty() ? "0" : hours).append(" giờ");
                    sub.append(" · Trạng thái: ").append(status);

                    List<ReviewAdapter.ActionSpec> actions = new ArrayList<>();
                    actions.add(new ReviewAdapter.ActionSpec("Duyệt công", 0xFF0F766E, () ->
                            showConfirmDialog("Duyệt chấm công",
                                    "Xác nhận duyệt bản ghi chấm công của " + str(obj, "studentName") + "?",
                                    "Duyệt", () -> submitReview(id, "APPROVE"))));
                    actions.add(new ReviewAdapter.ActionSpec("Từ chối", 0xFFB42318, () ->
                            showConfirmDialog("Từ chối chấm công",
                                    "Từ chối bản ghi chấm công của " + str(obj, "studentName") + "?",
                                    "Từ chối", () -> submitReview(id, "REJECT"))));

                    rows.add(new ReviewAdapter.ReviewRow(id, title, sub.toString(), actions));
                }
                showRows(rows);
            }

            @Override
            public void onFailure(@NonNull Call<JsonObject> call, @NonNull Throwable t) {
                if (call.isCanceled()) return;
                Log.w(TAG, "Load time records failed", t);
                showError("Không thể tải danh sách chấm công.");
            }
        });
    }

    private void submitReview(int id, String decision) {
        JsonObject body = new JsonObject();
        body.addProperty("decision", decision);
        ApiClient.getService(this).reviewTimeRecord(id, body).enqueue(new Callback<>() {
            @Override
            public void onResponse(@NonNull Call<JsonObject> call, @NonNull Response<JsonObject> response) {
                if (response.code() == 401) {
                    ApiClient.handleUnauthorized(TimeRecordsActivity.this);
                    return;
                }
                if (!response.isSuccessful()) {
                    showToast(ApiClient.extractError(response));
                    return;
                }
                showToast("Đã cập nhật bản ghi chấm công.");
                loadItems();
            }

            @Override
            public void onFailure(@NonNull Call<JsonObject> call, @NonNull Throwable t) {
                showToast("Không thể kết nối máy chủ.");
            }
        });
    }
}
