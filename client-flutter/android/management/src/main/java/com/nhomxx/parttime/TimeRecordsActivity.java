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
    protected void onReady(Bundle savedInstanceState) {
        super.onReady(savedInstanceState);
        titleView.setText("Chấm công cần duyệt");
        loadItems();
    }

    @Override
    protected void loadItems() {
        showLoading();
        Call<JsonObject> call = session.api.getAdminTimeRecords();
        trackCall(call);
        call.enqueue(new Callback<>() {
            @Override
            public void onResponse(@NonNull Call<JsonObject> call, @NonNull Response<JsonObject> response) {
                if (response.code() == 401) return;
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
                    sub.append("Ca ").append(str(obj, "workDate")).append(" · ")
                            .append(str(obj, "startTime")).append(" – ").append(str(obj, "endTime")).append("\n");
                    if ("CAN_DUYET_THU_CONG".equals(status)) {
                        sub.append("Cần duyệt tay · ").append(str(obj, "warning")).append("\n");
                    }
                    sub.append("Check-in: ").append(AppUi.localTimestamp(str(obj, "checkInAt")));
                    String checkOut = str(obj, "checkOutAt");
                    sub.append("\nCheck-out: ").append(checkOut.isEmpty() ? "Chưa ra ca" : AppUi.localTimestamp(checkOut));
                    String hours = str(obj, "hours");
                    sub.append("\nSố giờ: ").append(hours.isEmpty() ? "0" : hours).append(" giờ");

                    List<ReviewAdapter.ActionSpec> actions = new ArrayList<>();
                    if (!checkOut.isEmpty() && !hours.isEmpty() && obj.get("hours").getAsDouble() > 0)
                        actions.add(new ReviewAdapter.ActionSpec("Duyệt công", false, () ->
                            showConfirmDialog("Duyệt chấm công",
                                    "Xác nhận duyệt bản ghi chấm công của " + str(obj, "studentName") + "?",
                                    "Duyệt", () -> submitReview(id, "APPROVE"))));
                    actions.add(new ReviewAdapter.ActionSpec("Từ chối", true, () ->
                            showConfirmDialog("Từ chối chấm công",
                                    "Từ chối bản ghi chấm công của " + str(obj, "studentName") + "?",
                                    "Từ chối", () -> submitReview(id, "REJECT"))));

                    rows.add(new ReviewAdapter.ReviewRow(id, title, sub.toString(), str(obj, "status"), actions));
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

    private boolean submitting;
    private void submitReview(int id, String decision) {
        if (submitting) return;
        submitting=true;
        JsonObject body = new JsonObject();
        body.addProperty("decision", decision);
        session.api.reviewTimeRecord(id, body).enqueue(new Callback<>() {
            @Override
            public void onResponse(@NonNull Call<JsonObject> call, @NonNull Response<JsonObject> response) {
                submitting=false;
                if (response.code() == 401) return;
                if (!response.isSuccessful()) {
                    showToast(ApiClient.extractError(response));
                    return;
                }
                showToast("Đã cập nhật bản ghi chấm công.");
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
