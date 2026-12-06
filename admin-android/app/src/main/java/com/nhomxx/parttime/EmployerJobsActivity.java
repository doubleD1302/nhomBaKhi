package com.nhomxx.parttime;

import android.os.Bundle;
import android.text.InputType;
import android.util.Log;
import android.widget.ArrayAdapter;
import android.widget.Button;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.Spinner;

import androidx.annotation.NonNull;
import androidx.appcompat.app.AlertDialog;

import com.google.gson.JsonArray;
import com.google.gson.JsonElement;
import com.google.gson.JsonObject;

import java.util.ArrayList;
import java.util.List;

import retrofit2.Call;
import retrofit2.Callback;
import retrofit2.Response;

public class EmployerJobsActivity extends ReviewActivity {
    private static final String TAG = "NHOMXX_EmployerJobs";

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        titleView.setText("Tin tuyển dụng của tôi");
        addFilterChip("+ Đăng tin mới", true, v -> openCreateJobFlow());
        loadItems();
    }

    @Override
    protected void loadItems() {
        showLoading();
        Call<JsonArray> call = ApiClient.getService(this).getMyJobs();
        trackCall(call);
        call.enqueue(new Callback<>() {
            @Override
            public void onResponse(@NonNull Call<JsonArray> call, @NonNull Response<JsonArray> response) {
                if (response.code() == 401) {
                    ApiClient.handleUnauthorized(EmployerJobsActivity.this);
                    return;
                }
                if (!response.isSuccessful() || response.body() == null) {
                    showError(ApiClient.extractError(response));
                    return;
                }
                List<ReviewAdapter.ReviewRow> rows = new ArrayList<>();
                for (JsonElement elem : response.body()) {
                    if (!elem.isJsonObject()) continue;
                    JsonObject obj = elem.getAsJsonObject();
                    int id = numInt(obj, "id");
                    String title = str(obj, "title");
                    String status = str(obj, "status");
                    String reason = str(obj, "rejectionReason");

                    StringBuilder sub = new StringBuilder();
                    sub.append("Mã tin: #").append(id).append(" · Trạng thái: ").append(status);
                    String createdAt = str(obj, "createdAt");
                    if (!createdAt.isEmpty()) sub.append("\nNgày tạo: ").append(createdAt);
                    if (!reason.isEmpty()) sub.append("\nLý do từ chối/gỡ: ").append(reason);

                    rows.add(new ReviewAdapter.ReviewRow(id, title, sub.toString(), List.of()));
                }
                showRows(rows);
            }

            @Override
            public void onFailure(@NonNull Call<JsonArray> call, @NonNull Throwable t) {
                if (call.isCanceled()) return;
                Log.w(TAG, "Load employer jobs failed", t);
                showError("Không thể tải danh sách tin tuyển dụng của bạn.");
            }
        });
    }

    private void openCreateJobFlow() {
        ApiClient.getService(this).getCategories().enqueue(new Callback<>() {
            @Override
            public void onResponse(@NonNull Call<JsonArray> call, @NonNull Response<JsonArray> response) {
                if (!response.isSuccessful() || response.body() == null || response.body().isEmpty()) {
                    showToast("Chưa có nhóm việc nào trên hệ thống.");
                    return;
                }
                List<Integer> catIds = new ArrayList<>();
                List<String> catNames = new ArrayList<>();
                for (JsonElement elem : response.body()) {
                    if (!elem.isJsonObject()) continue;
                    JsonObject obj = elem.getAsJsonObject();
                    catIds.add(numInt(obj, "id"));
                    catNames.add(str(obj, "name"));
                }
                if (catIds.isEmpty()) {
                    showToast("Chưa có nhóm việc hợp lệ.");
                    return;
                }
                showCreateJobDialog(catIds, catNames);
            }

            @Override
            public void onFailure(@NonNull Call<JsonArray> call, @NonNull Throwable t) {
                showToast("Không thể tải danh sách nhóm việc.");
            }
        });
    }

    private void showCreateJobDialog(List<Integer> catIds, List<String> catNames) {
        ScrollView scroll = new ScrollView(this);
        LinearLayout box = new LinearLayout(this);
        box.setOrientation(LinearLayout.VERTICAL);
        int pad = Math.round(16 * getResources().getDisplayMetrics().density);
        box.setPadding(pad, pad / 2, pad, 0);
        scroll.addView(box);

        Spinner catSpinner = new Spinner(this);
        ArrayAdapter<String> spinnerAdapter = new ArrayAdapter<>(
                this, android.R.layout.simple_spinner_item, catNames);
        spinnerAdapter.setDropDownViewResource(android.R.layout.simple_spinner_dropdown_item);
        catSpinner.setAdapter(spinnerAdapter);
        box.addView(catSpinner);

        EditText titleEt = new EditText(this);
        titleEt.setHint("Tiêu đề công việc");
        box.addView(titleEt);

        EditText descEt = new EditText(this);
        descEt.setHint("Mô tả công việc");
        descEt.setMinLines(2);
        box.addView(descEt);

        EditText locationEt = new EditText(this);
        locationEt.setHint("Địa điểm (VD: Quận 1, TP.HCM)");
        box.addView(locationEt);

        EditText latEt = new EditText(this);
        latEt.setHint("Vĩ độ (latitude)");
        latEt.setText("10.7769");
        latEt.setInputType(InputType.TYPE_CLASS_NUMBER | InputType.TYPE_NUMBER_FLAG_DECIMAL | InputType.TYPE_NUMBER_FLAG_SIGNED);
        box.addView(latEt);

        EditText lonEt = new EditText(this);
        lonEt.setHint("Kinh độ (longitude)");
        lonEt.setText("106.7009");
        lonEt.setInputType(InputType.TYPE_CLASS_NUMBER | InputType.TYPE_NUMBER_FLAG_DECIMAL | InputType.TYPE_NUMBER_FLAG_SIGNED);
        box.addView(lonEt);

        EditText wageEt = new EditText(this);
        wageEt.setHint("Lương theo giờ (VNĐ)");
        wageEt.setText("35000");
        wageEt.setInputType(InputType.TYPE_CLASS_NUMBER);
        box.addView(wageEt);

        EditText headcountEt = new EditText(this);
        headcountEt.setHint("Số lượng cần tuyển");
        headcountEt.setText("2");
        headcountEt.setInputType(InputType.TYPE_CLASS_NUMBER);
        box.addView(headcountEt);

        AlertDialog dialog = new AlertDialog.Builder(this)
                .setTitle("Đăng tin tuyển dụng mới")
                .setView(scroll)
                .setNegativeButton("Hủy", null)
                .setPositiveButton("Đăng tin", null)
                .create();

        dialog.setOnShowListener(d -> {
            Button btn = dialog.getButton(AlertDialog.BUTTON_POSITIVE);
            btn.setOnClickListener(v -> {
                String title = titleEt.getText().toString().trim();
                String desc = descEt.getText().toString().trim();
                String loc = locationEt.getText().toString().trim();
                if (title.isEmpty()) {
                    titleEt.setError("Bắt buộc nhập tiêu đề");
                    return;
                }
                if (desc.isEmpty()) {
                    descEt.setError("Bắt buộc nhập mô tả");
                    return;
                }
                if (loc.isEmpty()) {
                    locationEt.setError("Bắt buộc nhập địa điểm");
                    return;
                }
                double lat;
                double lon;
                int wage;
                int count;
                try {
                    lat = Double.parseDouble(latEt.getText().toString().trim());
                    lon = Double.parseDouble(lonEt.getText().toString().trim());
                    wage = Integer.parseInt(wageEt.getText().toString().trim());
                    count = Integer.parseInt(headcountEt.getText().toString().trim());
                } catch (NumberFormatException ex) {
                    showToast("Vui lòng nhập số hợp lệ cho tọa độ, lương và số lượng.");
                    return;
                }
                if (lat < -90 || lat > 90 || lon < -180 || lon > 180 || wage < 1 || count < 1) {
                    showToast("Tọa độ, lương (>0) hoặc số lượng (>0) không hợp lệ.");
                    return;
                }

                btn.setEnabled(false);
                JsonObject body = new JsonObject();
                body.addProperty("categoryId", catIds.get(catSpinner.getSelectedItemPosition()));
                body.addProperty("title", title);
                body.addProperty("description", desc);
                body.addProperty("location", loc);
                body.addProperty("latitude", lat);
                body.addProperty("longitude", lon);
                body.addProperty("hourlyWage", wage);
                body.addProperty("headcount", count);

                ApiClient.getService(this).createJob(body).enqueue(new Callback<>() {
                    @Override
                    public void onResponse(@NonNull Call<JsonObject> call, @NonNull Response<JsonObject> response) {
                        btn.setEnabled(true);
                        if (response.code() == 401) {
                            dialog.dismiss();
                            ApiClient.handleUnauthorized(EmployerJobsActivity.this);
                            return;
                        }
                        if (!response.isSuccessful()) {
                            showToast(ApiClient.extractError(response));
                            return;
                        }
                        dialog.dismiss();
                        showToast("Đã gửi tin tuyển dụng chờ quản trị duyệt.");
                        loadItems();
                    }

                    @Override
                    public void onFailure(@NonNull Call<JsonObject> call, @NonNull Throwable t) {
                        btn.setEnabled(true);
                        showToast("Không thể kết nối máy chủ.");
                    }
                });
            });
        });
        dialog.show();
    }
}
