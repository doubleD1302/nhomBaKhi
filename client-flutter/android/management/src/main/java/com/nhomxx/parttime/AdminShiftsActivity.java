package com.nhomxx.parttime;

import android.os.Bundle;
import androidx.annotation.NonNull;
import com.google.gson.JsonElement;
import com.google.gson.JsonObject;
import java.util.ArrayList;
import java.util.List;
import retrofit2.Call;
import retrofit2.Callback;
import retrofit2.Response;

public class AdminShiftsActivity extends ReviewActivity {
    @Override protected void onReady(Bundle state) {
        super.onReady(state);
        titleView.setText("Quản lý ca làm");
        loadItems();
    }

    @Override protected void loadItems() {
        request(session.api.adminShifts(), true);
    }

    private void request(Call<JsonObject> call, boolean list) {
        trackCall(call);
        showLoading();
        call.enqueue(new Callback<>() {
            @Override public void onResponse(@NonNull Call<JsonObject> task, @NonNull Response<JsonObject> response) {
                if (task.isCanceled() || response.code() == 401) return;
                if (!response.isSuccessful() || response.body() == null) {
                    showError(ApiClient.extractError(response));
                    return;
                }
                if (!list) {
                    loadItems();
                    return;
                }
                List<ReviewAdapter.ReviewRow> rows = new ArrayList<>();
                for (JsonElement elem : response.body().getAsJsonArray("shifts")) {
                    JsonObject item = elem.getAsJsonObject();
                    int id = numInt(item, "id");
                    boolean closed = item.get("closed").getAsBoolean();
                    boolean ended = item.get("ended").getAsBoolean();
                    int claimed = numInt(item, "claimedWorkers");
                    int needed = numInt(item, "neededWorkers");
                    String subtitle = str(item, "company") + "\n" + str(item, "workDate")
                            + " · " + str(item, "startTime") + " – " + str(item, "endTime")
                            + "\nĐã nhận " + claimed + " / " + needed + " người";
                    List<ReviewAdapter.ActionSpec> actions = new ArrayList<>();
                    if (!ended) {
                        String label = closed ? "Mở nhận ca" : "Dừng nhận ca";
                        actions.add(new ReviewAdapter.ActionSpec(label, !closed, () ->
                            showConfirmDialog(label, "Ca đã nhận vẫn được giữ nguyên.", label, () -> {
                                JsonObject body = new JsonObject();
                                body.addProperty("closed", !closed);
                                request(session.api.changeShift(id, body), false);
                            })));
                    }
                    String status = ended ? "Đã kết thúc" : closed ? "Tạm dừng" : claimed >= needed ? "Đủ người" : "Đang mở";
                    rows.add(new ReviewAdapter.ReviewRow(id, str(item, "title"), subtitle, status, actions));
                }
                showRows(rows);
            }

            @Override public void onFailure(@NonNull Call<JsonObject> task, @NonNull Throwable error) {
                if (!task.isCanceled()) showError("Không kết nối được máy chủ.");
            }
        });
    }
}
