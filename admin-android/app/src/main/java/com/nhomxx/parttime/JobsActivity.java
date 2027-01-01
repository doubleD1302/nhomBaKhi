package com.nhomxx.parttime;

import android.os.Bundle;

import com.google.gson.JsonElement;
import com.google.gson.JsonObject;

import java.util.ArrayList;
import java.util.List;

/** Quản trị viên duyệt, gắn cờ và gỡ tin. */
public class JobsActivity extends ReviewActivity {
    static final String SHOW_APPROVED = "showApproved";

    static final String SHOW_FLAGGED = "showFlagged";
    private static final String[][] FILTERS = {{"CHO_DUYET", "Chờ duyệt"}, {"FLAGGED", "Bị gắn cờ"},
            {"DA_DUYET", "Đã duyệt"}, {"TU_CHOI", "Từ chối"}, {"DA_GO", "Đã gỡ"}};
    private static final String[] FLAG_REASONS = {"Yêu cầu đóng phí hoặc đặt cọc", "Lương cao bất thường",
            "Mô tả công việc không rõ", "Cần xác minh địa điểm làm việc"};
    private static final String[] REJECT_REASONS = {"Mô tả công việc không rõ", "Lương hoặc lịch làm chưa hợp lý",
            "Có yêu cầu thu phí hoặc đặt cọc", "Địa điểm làm việc không chính xác"};
    private static final String[] REMOVE_REASONS = {"Thu phí hoặc đòi đặt cọc", "Thông tin sai sự thật",
            "Nhiều sinh viên báo cáo"};

    private String filter = "CHO_DUYET";

    @Override protected void onReady(Bundle state) {
        super.onReady(state);
        if (getIntent().getBooleanExtra(SHOW_APPROVED, false)) filter = "DA_DUYET";
        if (getIntent().getBooleanExtra(SHOW_FLAGGED, false)) filter = "FLAGGED";
        titleView.setText("Tin tuyển dụng");
        setFilter("Lọc tin", FILTERS, filter, picked -> {
            filter = picked;
            loadItems();
        });
        loadItems();
    }

    @Override protected void loadItems() {
        load(session.api.getAdminJobs(filter), data -> {
            List<ReviewAdapter.Row> rows = new ArrayList<>();
            for (JsonElement item : data.getAsJsonArray("jobs")) rows.add(row(item.getAsJsonObject()));
            emptyText.setText("Không có tin nào trong mục này");
            showRows(rows);
        });
    }

    private ReviewAdapter.Row row(JsonObject job) {
        int id = numInt(job, "id");
        String title = str(job, "title"), status = str(job, "status"), flag = str(job, "flagReason");
        ReviewAdapter.Row row = new ReviewAdapter.Row(id, title,
                str(job, "company") + "  ·  " + formatVnd(numInt(job, "hourlyWage")) + "/giờ", status);
        StringBuilder details = new StringBuilder(str(job, "location")).append("\n\n").append(str(job, "description"));
        int reports = numInt(job, "openReports");
        if (reports > 0) details.append("\n\n").append(reports).append(" báo cáo đang chờ xử lý");
        if (!str(job, "rejectionReason").isEmpty()) details.append("\n\nLý do: ").append(str(job, "rejectionReason"));
        row.details = details.toString();
        row.flag = flag;
        row.shifts = job.getAsJsonArray("shifts");

        // Mục "Bị gắn cờ" gồm cả tin chờ duyệt lẫn đang hiển thị, nên xét theo từng tin.
        if (!"DA_DUYET".equals(status)) {
            row.primary("Duyệt", () -> Sheet.confirm(this, "Duyệt tin này?",
                    title + "\n\nHãy chắc rằng tin không thu phí, không giữ giấy tờ và lương hợp lý.",
                    "Duyệt tin", false, () -> review(id, "APPROVE", null)));
        }
        if (flag.isEmpty()) {
            row.menu(R.drawable.ic_flag, "Gắn cờ để kiểm tra", () -> Sheet.reason(this, "Vì sao gắn cờ?",
                    FLAG_REASONS, "Gắn cờ", why -> review(id, "FLAG", why)));
        } else {
            row.menu(R.drawable.ic_check, "Bỏ cờ", () -> review(id, "UNFLAG", null));
        }
        if ("CHO_DUYET".equals(status)) {
            row.danger(R.drawable.ic_close, "Từ chối tin", () -> Sheet.reason(this, "Vì sao từ chối?",
                    REJECT_REASONS, "Từ chối", why -> review(id, "REJECT", why)));
        }
        if (!"DA_GO".equals(status)) {
            row.danger(R.drawable.ic_trash, "Gỡ tin", () -> Sheet.reason(this, "Vì sao gỡ tin?",
                    REMOVE_REASONS, "Gỡ tin", why -> review(id, "REMOVE", why)));
        }
        return row;
    }

    private void review(int id, String decision, String reason) {
        JsonObject body = new JsonObject();
        body.addProperty("decision", decision);
        if (reason != null) body.addProperty("reason", reason);
        send(decision.endsWith("FLAG") ? session.api.flagJob(id, body) : session.api.reviewJob(id, body), done -> {
            showToast("Đã cập nhật tin");
            loadItems();
        });
    }
}
