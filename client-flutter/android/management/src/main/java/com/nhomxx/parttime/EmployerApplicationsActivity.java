package com.nhomxx.parttime;

import android.os.Bundle;

import com.google.gson.JsonArray;
import com.google.gson.JsonElement;
import com.google.gson.JsonObject;

import java.util.ArrayList;
import java.util.List;

/** Đơn ứng tuyển. Nhận ứng viên thì các ca đã chọn được xếp luôn. */
public class EmployerApplicationsActivity extends ReviewActivity {
    private static final String[][] FILTERS = {{"CHO_DUYET", "Chờ duyệt"}, {"", "Tất cả"}, {"DA_DUYET", "Đã nhận"},
            {"TU_CHOI", "Từ chối"}};

    private String filter;
    private JsonArray applications;

    @Override protected boolean canOpen(Session session) { return session.isEmployer(); }

    @Override protected void onReady(Bundle state) {
        super.onReady(state);
        titleView.setText("Ứng viên");
        filter = getIntent().getBooleanExtra("pending", false) ? "CHO_DUYET" : "";
        setFilter("Lọc ứng viên", FILTERS, filter, picked -> {
            filter = picked;
            if (applications != null) display();
        });
        loadItems();
    }

    @Override protected void loadItems() {
        load(session.api.getEmployerApplications(), data -> {
            applications = data;
            display();
        });
    }

    private void display() {
        List<ReviewAdapter.Row> rows = new ArrayList<>();
        for (JsonElement item : applications) {
            JsonObject application = item.getAsJsonObject();
            if (filter.isEmpty() || filter.equals(str(application, "status"))) rows.add(row(application));
        }
        emptyText.setText("CHO_DUYET".equals(filter) ? "Đã xử lý hết đơn" : "Chưa có ứng viên");
        showRows(rows);
    }

    private ReviewAdapter.Row row(JsonObject application) {
        int id = numInt(application, "id");
        String name = str(application, "studentName"), job = str(application, "title"), status = str(application, "status");
        ReviewAdapter.Row row = new ReviewAdapter.Row(id, name, job + "\n" + reputation(application), status);
        StringBuilder details = new StringBuilder("\n").append(str(application, "email"));
        for (String key : new String[]{"school", "major"}) {
            if (!str(application, key).isEmpty()) details.append("\n").append(str(application, key));
        }
        if (!str(application, "skills").isEmpty()) details.append("\nKỹ năng: ").append(str(application, "skills"));
        row.details = details.toString();

        JsonArray shifts = application.getAsJsonArray("shifts");
        int chosen = shifts == null ? 0 : shifts.size();
        row.scheduleHeading = "Ca đã chọn";
        if (chosen > 0) row.shifts = shifts;
        if ("CHO_DUYET".equals(status)) {
            row.primary("Nhận", () -> Sheet.confirm(this, "Nhận " + name + "?",
                    job + (chosen > 0 ? "\n" + chosen + " ca đã chọn sẽ được xếp luôn." : ""), "Nhận ứng viên", false,
                    () -> decide(id, "DA_DUYET")));
            row.danger(R.drawable.ic_close, "Từ chối", () -> Sheet.confirm(this, "Từ chối " + name + "?",
                    "Sinh viên sẽ nhận được thông báo.", "Từ chối", true, () -> decide(id, "TU_CHOI")));
        }
        return row;
    }

    /** Uy tín lấy từ các ca đã làm: "4,5 ★ · 12 ca đã làm · vắng 1". */
    private String reputation(JsonObject application) {
        int done = numInt(application, "completedShifts"), absent = numInt(application, "absentShifts");
        if (done + absent == 0) return "Chưa làm ca nào trên HakiJob";
        String stars = str(application, "rating").isEmpty() ? "" : str(application, "rating").replace('.', ',') + " ★  ·  ";
        return stars + done + " ca đã làm" + (absent == 0 ? "" : "  ·  vắng " + absent);
    }

    private void decide(int id, String decision) {
        JsonObject body = new JsonObject();
        body.addProperty("decision", decision);
        send(session.api.reviewEmployerApplication(id, body), result -> {
            int assigned = result == null ? 0 : numInt(result, "assignedShifts");
            int skipped = result == null ? 0 : numInt(result, "skippedShifts");
            showToast(skipped > 0 ? "Đã xếp " + assigned + " ca, " + skipped + " ca hết chỗ hoặc trùng lịch"
                    : assigned > 0 ? "Đã nhận và xếp " + assigned + " ca" : "Đã cập nhật đơn");
            loadItems();
        });
    }
}
