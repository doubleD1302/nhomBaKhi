package com.nhomxx.parttime;

import android.os.Bundle;

import com.google.gson.JsonElement;
import com.google.gson.JsonObject;

import java.util.ArrayList;
import java.util.List;

/** Quản trị viên xử lý giờ công, khiếu nại của sinh viên được xếp lên đầu. */
public class TimeRecordsActivity extends ReviewActivity {
    @Override protected void onReady(Bundle state) {
        super.onReady(state);
        titleView.setText("Chấm công cần duyệt");
        emptyText.setText("Đã xử lý hết");
        loadItems();
    }

    @Override protected void loadItems() {
        load(session.api.getAdminTimeRecords(), data -> {
            List<ReviewAdapter.Row> rows = new ArrayList<>();
            for (JsonElement item : data.getAsJsonArray("timeRecords")) rows.add(row(item.getAsJsonObject()));
            showRows(rows);
        });
    }

    private ReviewAdapter.Row row(JsonObject record) {
        int id = numInt(record, "id");
        boolean disputed = record.get("disputed").getAsBoolean();
        String hours = str(record, "hours");
        boolean complete = !str(record, "checkOutAt").isEmpty() && !hours.isEmpty() && Double.parseDouble(hours) > 0;

        ReviewAdapter.Row row = new ReviewAdapter.Row(id, str(record, "studentName"),
                "Vào " + AppUi.clock(str(record, "checkInAt")) + "  ·  Ra " + AppUi.clock(str(record, "checkOutAt"))
                        + "\n" + str(record, "title"), disputed ? "KHIEU_NAI" : str(record, "status"));
        row.day = AppUi.shortDay(str(record, "workDate")) + ", " + AppUi.shiftTimes(record);
        if (complete) row.trailing = AppUi.hours(Double.parseDouble(hours));
        row.flag = str(record, "warning");
        if (!str(record, "explanation").isEmpty()) row.details = "\nGiải trình: “" + str(record, "explanation") + "”";
        if (complete) row.primary("Duyệt", () -> review(id, "APPROVE"));
        row.danger(R.drawable.ic_close, "Từ chối công", () -> Sheet.confirm(this, "Từ chối giờ công này?",
                "Ca này sẽ không được tính lương cho " + str(record, "studentName") + ".", "Từ chối", true,
                () -> review(id, "REJECT")));
        return row;
    }

    private void review(int id, String decision) {
        JsonObject body = new JsonObject();
        body.addProperty("decision", decision);
        send(session.api.reviewTimeRecord(id, body), done -> {
            showToast("APPROVE".equals(decision) ? "Đã duyệt giờ công" : "Đã từ chối giờ công");
            loadItems();
        });
    }
}
