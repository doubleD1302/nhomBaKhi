package com.nhomxx.parttime;

import android.os.Bundle;

import com.google.gson.JsonElement;
import com.google.gson.JsonObject;

import java.util.ArrayList;
import java.util.List;

/** Quản trị viên xác minh và khóa nhà tuyển dụng. */
public class EmployersActivity extends ReviewActivity {
    private static final String[][] FILTERS = {{"CHO_DUYET", "Chờ duyệt"}, {"DA_DUYET", "Đã duyệt"},
            {"TU_CHOI", "Từ chối"}, {"BI_KHOA", "Bị khóa"}};
    private static final String[] REJECT_REASONS = {"Giấy phép không mở được hoặc không khớp", "Sai mã số thuế",
            "Thiếu địa chỉ hoặc thông tin liên hệ"};
    private static final String[] BLOCK_REASONS = {"Lừa đảo sinh viên", "Nhiều tin vi phạm", "Hồ sơ giả mạo"};

    private String filter = "CHO_DUYET";

    @Override protected void onReady(Bundle state) {
        super.onReady(state);
        titleView.setText("Công ty");
        setFilter("Lọc công ty", FILTERS, filter, picked -> {
            filter = picked;
            loadItems();
        });
        loadItems();
    }

    @Override protected void loadItems() {
        load(session.api.getAdminEmployers(filter), data -> {
            List<ReviewAdapter.Row> rows = new ArrayList<>();
            for (JsonElement item : data.getAsJsonArray("employers")) rows.add(row(item.getAsJsonObject()));
            emptyText.setText("Không có công ty nào trong mục này");
            showRows(rows);
        });
    }

    private ReviewAdapter.Row row(JsonObject company) {
        int id = numInt(company, "id");
        String name = str(company, "companyName"), status = str(company, "status");
        String taxCode = str(company, "taxCode"), address = str(company, "address"), license = str(company, "licenseUrl");
        boolean complete = !name.trim().isEmpty() && !taxCode.trim().isEmpty() && !address.trim().isEmpty() && AppUi.validLicense(license);

        ReviewAdapter.Row row = new ReviewAdapter.Row(id, name.isEmpty() ? "Chưa điền tên công ty" : name,
                "MST " + (taxCode.isEmpty() ? "chưa có" : taxCode) + "\n" + address, status);
        StringBuilder details = new StringBuilder("\n").append(str(company, "contactName")).append("\n")
                .append(str(company, "email"));
        if (!str(company, "phone").isEmpty()) details.append("\n").append(str(company, "phone"));
        if (!license.isEmpty()) details.append("\n\nGiấy phép: ").append(license);
        if (!str(company, "rejectionReason").isEmpty()) details.append("\n\nLý do: ").append(str(company, "rejectionReason"));
        row.details = details.toString();
        if (!complete && "CHO_DUYET".equals(status)) row.flag = "Hồ sơ chưa đủ để xác minh";

        if (complete && !"DA_DUYET".equals(status) && !"BI_KHOA".equals(status)) {
            row.primary("Duyệt", () -> Sheet.confirm(this, "Xác minh công ty này?",
                    name + "\n\nSau khi duyệt, tin của công ty được hiển thị cho sinh viên.",
                    "Duyệt công ty", false, () -> review(id, "APPROVE", null)));
        }
        if ("CHO_DUYET".equals(status)) {
            row.danger(R.drawable.ic_close, "Từ chối hồ sơ", () -> Sheet.reason(this, "Vì sao từ chối?",
                    REJECT_REASONS, "Từ chối", why -> review(id, "REJECT", why)));
        }
        if (!"BI_KHOA".equals(status)) {
            row.danger(R.drawable.ic_block, "Khóa tài khoản", () -> Sheet.reason(this, "Vì sao khóa tài khoản?",
                    BLOCK_REASONS, "Khóa tài khoản", why -> review(id, "BLOCK", why)));
        }
        return row;
    }

    private void review(int id, String decision, String reason) {
        JsonObject body = new JsonObject();
        body.addProperty("decision", decision);
        if (reason != null) body.addProperty("reason", reason);
        send(session.api.reviewEmployer(id, body), done -> {
            showToast("Đã cập nhật công ty");
            loadItems();
        });
    }
}
