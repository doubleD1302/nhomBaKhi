package com.nhomxx.parttime;

import android.content.ClipData;
import android.content.ClipboardManager;
import android.content.Intent;
import android.graphics.Bitmap;
import android.os.Bundle;

import com.google.gson.JsonElement;
import com.google.gson.JsonObject;

import java.util.ArrayList;
import java.util.List;

/**
 * Bảng công tháng của nhà tuyển dụng: tiền công từng người, cộng tự động từ các ca.
 * Quản trị viên chốt kỳ lương xong thì có nút trả lương, kèm cách sinh viên muốn nhận.
 */
public class WageSheetActivity extends ReviewActivity {
    private String period = Months.recent()[0][0];

    @Override protected boolean canOpen(Session session) { return session.isEmployer(); }

    @Override protected void onReady(Bundle state) {
        super.onReady(state);
        titleView.setText("Bảng công");
        emptyText.setText("Tháng này chưa có ca nào diễn ra");
        setFilter("Chọn tháng", Months.recent(), period, picked -> {
            period = picked;
            loadItems();
        });
        loadItems();
    }

    @Override protected void loadItems() {
        load(session.api.getWageSheet(period), data -> {
            JsonObject totals = data.getAsJsonObject("totals");
            SummaryCard.show(findViewById(R.id.reviewSummary), "Tiền công tạm tính",
                    formatVnd(pay(totals)), new String[][]{{formatVnd(numInt(totals, "approvedPay")), "Đã duyệt"},
                            {formatVnd(numInt(totals, "pendingPay")), "Chờ duyệt"},
                            {AppUi.hours(totals.get("hours").getAsDouble()), "Tổng giờ"}});
            List<ReviewAdapter.Row> rows = new ArrayList<>();
            StringBuilder text = new StringBuilder("Bảng công ").append(period);
            for (JsonElement item : data.getAsJsonArray("students")) {
                JsonObject student = item.getAsJsonObject();
                rows.add(row(student));
                text.append("\n").append(str(student, "studentName")).append(": ")
                        .append(AppUi.hours(student.get("hours").getAsDouble())).append(", ").append(formatVnd(pay(student)));
            }
            text.append("\nTổng: ").append(formatVnd(pay(totals)));
            if (rows.isEmpty()) headerAction.setVisibility(android.view.View.GONE);
            else setHeaderAction(R.drawable.ic_share, "Chia sẻ", () -> share(text.toString()));
            showRows(rows);
        });
    }

    private ReviewAdapter.Row row(JsonObject student) {
        int violations = numInt(student, "violations"), absent = numInt(student, "absent");
        ReviewAdapter.Row row = new ReviewAdapter.Row(numInt(student, "studentId"), str(student, "studentName"),
                numInt(student, "shifts") + " ca  ·  " + AppUi.hours(student.get("hours").getAsDouble()), stage(student));
        // Đã chốt thì hiện đúng số phải trả, chưa chốt thì hiện số tạm tính.
        row.trailing = formatVnd(row.status.isEmpty() ? pay(student) : numInt(student.getAsJsonObject("payroll"), "amount"));
        if (violations > 0) row.flag = violations + " vi phạm" + (absent > 0 ? ", vắng " + absent + " ca" : "");
        row.details = "\nĐã duyệt: " + formatVnd(numInt(student, "approvedPay"))
                + "\nChờ duyệt: " + formatVnd(numInt(student, "pendingPay"));
        if ("CHO_TRA".equals(row.status)) row.primary("Trả lương", () -> pay(student, student.getAsJsonObject("payroll")));
        return row;
    }

    /** Kỳ lương chưa chốt thì không có nhãn. */
    private static String stage(JsonObject student) {
        if (!student.has("payroll") || student.get("payroll").isJsonNull()) return "";
        JsonObject payroll = student.getAsJsonObject("payroll");
        if (!str(payroll, "receivedAt").isEmpty()) return "DA_NHAN_TIEN";
        return str(payroll, "paidAt").isEmpty() ? "CHO_TRA" : "DA_TRA";
    }

    /** Ứng dụng không chuyển tiền: hiện nơi nhận để nhà tuyển dụng tự trả, rồi đánh dấu. */
    private void pay(JsonObject student, JsonObject payroll) {
        JsonObject payout = payroll.getAsJsonObject("payout");
        String account = str(payout, "account");
        String where = switch (str(payout, "method")) {
            case "TIEN_MAT" -> "Nhận bằng tiền mặt";
            case "NGAN_HANG", "VI_DIEN_TU" -> str(payout, "provider") + "\n" + account + "\n" + str(payout, "holder");
            default -> "Sinh viên chưa chọn cách nhận. Hãy hỏi trực tiếp trước khi trả.";
        };
        Sheet sheet = new Sheet(this, "Trả " + formatVnd(numInt(payroll, "amount")))
                .note(str(student, "studentName"));
        Bitmap qr = QrCode.draw(str(payroll, "qr"));
        if (qr != null) {
            sheet.add(QrCode.view(this, qr), 12)
                    .note("Quét bằng app ngân hàng, số tiền và nội dung đã điền sẵn. Kiểm tra tên người nhận trước khi chuyển.");
        }
        sheet.note(where);
        if (qr != null && QrCode.canSave()) {
            sheet.option(R.drawable.ic_photo, "Lưu mã QR vào thư viện ảnh", false, () -> showToast(
                    QrCode.save(this, qr, "HakiJob-luong-" + numInt(payroll, "payrollId")) ? "Đã lưu mã QR" : "Không lưu được ảnh"));
        }
        if (!account.isEmpty()) sheet.option(R.drawable.ic_copy, "Sao chép số tài khoản", false, () -> copy(account));
        sheet.button("Tôi đã trả lương", false, () -> {
            send(session.api.markPaid(numInt(payroll, "payrollId")), done -> {
                showToast("Đã báo cho sinh viên");
                loadItems();
            });
            return true;
        }).show();
    }

    private void copy(String account) {
        getSystemService(ClipboardManager.class).setPrimaryClip(ClipData.newPlainText("Số tài khoản", account));
        showToast("Đã sao chép");
    }

    private static int pay(JsonObject line) { return numInt(line, "approvedPay") + numInt(line, "pendingPay"); }

    private void share(String text) {
        startActivity(Intent.createChooser(new Intent(Intent.ACTION_SEND).setType("text/plain")
                .putExtra(Intent.EXTRA_TEXT, text), "Chia sẻ bảng công"));
    }
}
