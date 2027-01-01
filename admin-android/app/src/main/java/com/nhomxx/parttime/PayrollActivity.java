package com.nhomxx.parttime;

import android.os.Bundle;

import com.google.gson.JsonElement;
import com.google.gson.JsonObject;

import java.util.ArrayList;
import java.util.List;

/** Quản trị viên chốt lương từng tháng: tính từ giờ công đã duyệt rồi duyệt chi trả. */
public class PayrollActivity extends ReviewActivity {
    private static final String STATE_PERIOD = "state_period";
    private String period = Months.recent()[0][0];

    @Override protected void onReady(Bundle state) {
        super.onReady(state);
        if (state != null) period = state.getString(STATE_PERIOD, period);
        titleView.setText("Bảng lương");
        emptyText.setText("Tháng này chưa có bảng lương.\nBấm Tính lương để tổng hợp giờ công đã duyệt.");
        setFilter("Chọn tháng", Months.recent(), period, picked -> {
            period = picked;
            loadItems();
        });
        setHeaderAction(R.drawable.ic_refresh, "Tính lương", this::calculate);
        loadItems();
    }

    @Override protected void onSaveInstanceState(Bundle state) {
        state.putString(STATE_PERIOD, period);
        super.onSaveInstanceState(state);
    }

    @Override protected void loadItems() {
        load(session.api.getAdminPayroll(period), data -> {
            List<ReviewAdapter.Row> rows = new ArrayList<>();
            for (JsonElement item : data.getAsJsonArray("payroll")) rows.add(row(item.getAsJsonObject()));
            showRows(rows);
        });
    }

    private ReviewAdapter.Row row(JsonObject line) {
        int id = numInt(line, "id");
        String amount = formatVnd(Math.round(line.get("totalAmount").getAsDouble()));
        ReviewAdapter.Row row = new ReviewAdapter.Row(id, str(line, "studentName"),
                str(line, "company") + "\n" + AppUi.hours(line.get("totalHours").getAsDouble()), str(line, "status"));
        row.trailing = amount;
        if ("CHO_DUYET".equals(str(line, "status"))) {
            row.primary("Duyệt chi", () -> Sheet.confirm(this, "Duyệt chi " + amount + "?",
                    "Trả cho " + str(line, "studentName") + ". Sau khi duyệt, giờ công của tháng này không sửa được nữa.",
                    "Duyệt chi", false, () -> send(session.api.approvePayroll(id), done -> {
                        showToast("Đã duyệt chi");
                        loadItems();
                    })));
        }
        return row;
    }

    private void calculate() {
        JsonObject body = new JsonObject();
        body.addProperty("period", period);
        send(session.api.calculatePayroll(body), done -> {
            showToast("Đã tính lương");
            loadItems();
        });
    }
}
