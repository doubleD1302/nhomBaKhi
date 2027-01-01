package com.nhomxx.parttime;

import android.os.Bundle;
import android.view.Gravity;
import android.view.View;
import android.widget.EditText;
import android.widget.ImageView;
import android.widget.LinearLayout;

import com.google.gson.JsonElement;
import com.google.gson.JsonObject;

import java.util.ArrayList;
import java.util.List;

/** Một ca: ai vào, ra lúc nào, tiền công và vi phạm. Nhà tuyển dụng duyệt công tại đây. */
public class ShiftAttendanceActivity extends ReviewActivity {
    static final String SHIFT_ID = "shiftId";
    private static final String[] REJECT_REASONS = {"Không đến làm", "Rời ca trước giờ mà không báo",
            "Giờ chấm công không đúng thực tế"};

    private int shiftId;
    private JsonObject shift;

    @Override protected boolean canOpen(Session session) { return session.isEmployer(); }

    @Override protected void onReady(Bundle state) {
        super.onReady(state);
        shiftId = getIntent().getIntExtra(SHIFT_ID, 0);
        titleView.setText("Chấm công");
        emptyText.setText("Chưa có ai nhận ca này");
        loadItems();
    }

    @Override protected void loadItems() {
        load(session.api.getAttendance(shiftId), data -> {
            shift = data.getAsJsonObject("shift");
            JsonObject summary = data.getAsJsonObject("summary");
            int workers = numInt(summary, "shifts"), ready = numInt(summary, "readyToApprove");
            titleView.setText(str(shift, "title"));
            SummaryCard.show(findViewById(R.id.reviewSummary),
                    AppUi.shiftDay(str(shift, "workDate")) + ", " + AppUi.shiftTimes(shift),
                    formatVnd(numInt(summary, "approvedPay") + numInt(summary, "pendingPay")),
                    new String[][]{{numInt(summary, "checkedIn") + "/" + workers, "Đã vào ca"},
                            {AppUi.hours(summary.get("hours").getAsDouble()), "Giờ làm"},
                            {String.valueOf(numInt(summary, "violations")), "Vi phạm"}});
            // Duyệt một lần mọi công đúng giờ, chỉ còn phải xem các trường hợp có vi phạm.
            if (ready > 0) setHeaderAction(R.drawable.ic_check, "Duyệt " + ready, this::approveClean);
            else headerAction.setVisibility(View.GONE);

            List<ReviewAdapter.Row> rows = new ArrayList<>();
            for (JsonElement item : data.getAsJsonArray("workers")) rows.add(row(item.getAsJsonObject()));
            showRows(rows);
        });
    }

    private ReviewAdapter.Row row(JsonObject worker) {
        int attendanceId = numInt(worker, "attendanceId");
        String name = str(worker, "studentName"), state = str(worker, "state"), review = str(worker, "reviewStatus");
        boolean arrived = !str(worker, "checkInAt").isEmpty();
        boolean disputed = worker.get("disputed").getAsBoolean();
        boolean open = ("CHO_DUYET".equals(review) || "CAN_DUYET_THU_CONG".equals(review)) && !disputed;

        ReviewAdapter.Row row = new ReviewAdapter.Row(numInt(worker, "claimId"), name,
                arrived ? "Vào " + AppUi.clock(str(worker, "checkInAt")) + "  ·  Ra " + AppUi.clock(str(worker, "checkOutAt"))
                        + "  ·  " + AppUi.hours(worker.get("hours").getAsDouble()) : "Chưa chấm công",
                disputed && "CAN_DUYET_THU_CONG".equals(review) ? "KHIEU_NAI" : "DA_XONG".equals(state) ? review : state);
        if (arrived) row.trailing = formatVnd(numInt(worker, "pay"));
        row.flag = violations(worker, state);
        StringBuilder details = new StringBuilder();
        if (!str(worker, "explanation").isEmpty()) details.append("\nGiải trình: “").append(str(worker, "explanation")).append("”");
        if (!str(worker, "rejectReason").isEmpty()) details.append("\nLý do từ chối: ").append(str(worker, "rejectReason"));
        if (!str(worker, "myStars").isEmpty()) details.append("\nBạn đã đánh giá ").append(str(worker, "myStars")).append(" ★");
        row.details = details.toString();

        if (open && "DA_XONG".equals(state)) row.primary("Duyệt công", () -> review(attendanceId, "APPROVE", null));
        if (open && "THIEU_GIO_RA".equals(state)) row.primary("Nhập giờ ra", () -> addCheckOut(attendanceId));
        boolean canRate = arrived && worker.get("ended").getAsBoolean() && str(worker, "myStars").isEmpty();
        if (canRate) row.menu(R.drawable.ic_star, "Đánh giá", () -> rate(numInt(worker, "claimId"), name));
        if (open && worker.get("ended").getAsBoolean()) {
            row.danger(R.drawable.ic_close, "Từ chối công", () -> Sheet.reason(this, "Vì sao từ chối công?",
                    REJECT_REASONS, "Từ chối", why -> review(attendanceId, "REJECT", why)));
        }
        return row;
    }

    /** Các vi phạm, bỏ loại đã thể hiện ở nhãn trạng thái. */
    private String violations(JsonObject worker, String state) {
        List<String> labels = new ArrayList<>();
        for (JsonElement item : worker.getAsJsonArray("violations")) {
            if (!state.equals(str(item.getAsJsonObject(), "type"))) labels.add(str(item.getAsJsonObject(), "label"));
            else if ("CHUA_VAO".equals(state)) labels.add(str(item.getAsJsonObject(), "label"));
        }
        return String.join("  ·  ", labels);
    }

    private void approveClean() {
        send(session.api.approveClean(shiftId), done -> {
            showToast("Đã duyệt " + numInt(done, "approved") + " công đúng giờ");
            loadItems();
        });
    }

    private void review(int attendanceId, String decision, String reason) {
        JsonObject body = new JsonObject();
        body.addProperty("decision", decision);
        if (reason != null) body.addProperty("reason", reason);
        send(session.api.reviewAttendance(attendanceId, body), done -> {
            showToast("APPROVE".equals(decision) ? "Đã duyệt công" : "Đã từ chối công");
            loadItems();
        });
    }

    private void addCheckOut(int attendanceId) {
        Pickers.time(this, "Sinh viên ra ca lúc mấy giờ?", AppUi.shiftTime(str(shift, "endTime")), time -> {
            JsonObject body = new JsonObject();
            body.addProperty("time", time);
            send(session.api.addCheckOut(attendanceId, body), done -> {
                showToast("Đã thêm giờ ra " + time);
                loadItems();
            });
        });
    }

    private void rate(int claimId, String name) {
        int[] stars = {5};
        LinearLayout form = new LinearLayout(this);
        form.setOrientation(LinearLayout.VERTICAL);
        LinearLayout row = new LinearLayout(this);
        row.setGravity(Gravity.CENTER);
        int size = Math.round(44 * getResources().getDisplayMetrics().density);
        for (int i = 1; i <= 5; i++) {
            int value = i;
            ImageView star = new ImageView(this);
            star.setImageResource(R.drawable.ic_star);
            star.setPadding(size / 7, size / 7, size / 7, size / 7);
            star.setContentDescription(i + " sao");
            star.setOnClickListener(v -> {
                stars[0] = value;
                paint(row, value);
            });
            row.addView(star, size, size);
        }
        paint(row, stars[0]);
        form.addView(row, -1, -2);
        EditText comment = AppUi.addField(form, "Nhận xét (không bắt buộc)");
        new Sheet(this, "Đánh giá " + name).add(form, 10).button("Gửi đánh giá", false, () -> {
            String text = comment.getText().toString().trim();
            if (text.length() > 300) {
                comment.setError("Tối đa 300 ký tự");
                return false;
            }
            JsonObject body = new JsonObject();
            body.addProperty("stars", stars[0]);
            body.addProperty("comment", text);
            send(session.api.rate(claimId, body), done -> {
                showToast("Đã gửi đánh giá");
                loadItems();
            });
            return true;
        }).show();
    }

    private void paint(LinearLayout row, int stars) {
        for (int i = 0; i < row.getChildCount(); i++) {
            ((ImageView) row.getChildAt(i)).setColorFilter(getColor(i < stars ? R.color.gold : R.color.card_border));
        }
    }
}
