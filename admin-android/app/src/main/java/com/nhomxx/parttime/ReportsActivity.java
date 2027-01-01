package com.nhomxx.parttime;

import android.os.Bundle;

import com.google.gson.JsonElement;
import com.google.gson.JsonObject;

import java.util.ArrayList;
import java.util.List;

/** Báo cáo lừa đảo từ sinh viên và bình luận bị gắn cờ. */
public class ReportsActivity extends ReviewActivity {
    static final String SHOW_COMMENTS = "showComments";
    private static final String FLAGGED_COMMENTS = "BINH_LUAN";

    private static final String[][] FILTERS = {{"CHO_XU_LY", "Báo cáo chờ xử lý"}, {FLAGGED_COMMENTS, "Bình luận bị gắn cờ"},
            {"CONFIRMED", "Có vi phạm"}, {"DISMISSED", "Đã bác bỏ"}};
    private static final String[] CONFIRM_REASONS = {"Tin thu phí hoặc đòi đặt cọc", "Thông tin trong tin sai sự thật",
            "Công ty không có thật"};
    private static final String[] DISMISS_REASONS = {"Không đủ bằng chứng", "Đã xác minh, tin hợp lệ", "Báo cáo nhầm tin"};

    private String filter = "CHO_XU_LY";

    @Override protected void onReady(Bundle state) {
        super.onReady(state);
        titleView.setText(R.string.violation_reports);
        if (getIntent().getBooleanExtra(SHOW_COMMENTS, false)) filter = FLAGGED_COMMENTS;
        setFilter("Lọc báo cáo", FILTERS, filter, picked -> {
            filter = picked;
            loadItems();
        });
        loadItems();
    }

    @Override protected void loadItems() {
        boolean comments = FLAGGED_COMMENTS.equals(filter);
        load(comments ? session.api.getFlaggedComments() : session.api.getAdminReports(filter), data -> {
            List<ReviewAdapter.Row> rows = new ArrayList<>();
            for (JsonElement item : data.getAsJsonArray(comments ? "comments" : "reports")) {
                rows.add(comments ? commentRow(item.getAsJsonObject()) : reportRow(item.getAsJsonObject()));
            }
            emptyText.setText("Không có gì cần xem");
            showRows(rows);
        });
    }

    private ReviewAdapter.Row reportRow(JsonObject report) {
        int id = numInt(report, "id");
        ReviewAdapter.Row row = new ReviewAdapter.Row(id, str(report, "title"), str(report, "description"), str(report, "status"));
        String evidence = str(report, "evidenceUrl");
        row.details = "\nNgười báo cáo: " + str(report, "reporter") + (evidence.isEmpty() ? "" : "\nBằng chứng: " + evidence);
        if ("CHO_XU_LY".equals(filter)) {
            row.primary("Có vi phạm", () -> Sheet.reason(this, "Vi phạm gì?", CONFIRM_REASONS, "Xác nhận vi phạm",
                    why -> review(id, "CONFIRMED", why)));
            row.menu(R.drawable.ic_close, "Bác bỏ báo cáo", () -> Sheet.reason(this, "Vì sao bác bỏ?", DISMISS_REASONS,
                    "Bác bỏ", why -> review(id, "DISMISSED", why)));
        }
        return row;
    }

    private ReviewAdapter.Row commentRow(JsonObject comment) {
        int id = numInt(comment, "id");
        ReviewAdapter.Row row = new ReviewAdapter.Row(id, "“" + str(comment, "content") + "”",
                str(comment, "author") + "  ·  " + AppUi.timeAgo(str(comment, "createdAt")), "");
        row.details = "Tin: " + str(comment, "title");
        row.flag = str(comment, "flagReason");
        row.primary("Ẩn bình luận", () -> Sheet.confirm(this, "Ẩn bình luận này?",
                "Câu trả lời bên dưới cũng bị ẩn. Người viết sẽ được báo.", "Ẩn bình luận", true, () -> reviewComment(id, "HIDE")));
        row.menu(R.drawable.ic_check, "Giữ lại và bỏ cờ", () -> reviewComment(id, "KEEP"));
        return row;
    }

    private void reviewComment(int id, String decision) {
        JsonObject body = new JsonObject();
        body.addProperty("decision", decision);
        send(session.api.reviewComment(id, body), done -> {
            showToast("HIDE".equals(decision) ? "Đã ẩn bình luận" : "Đã bỏ cờ");
            loadItems();
        });
    }

    private void review(int id, String decision, String conclusion) {
        JsonObject body = new JsonObject();
        body.addProperty("decision", decision);
        body.addProperty("conclusion", conclusion);
        send(session.api.reviewReport(id, body), done -> {
            showToast("Đã lưu kết luận");
            loadItems();
        });
    }
}
