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

import java.text.SimpleDateFormat;
import java.util.ArrayList;
import java.util.Calendar;
import java.util.List;
import java.util.Locale;

import retrofit2.Call;
import retrofit2.Callback;
import retrofit2.Response;

public class EmployerShiftsActivity extends ReviewActivity {
    private static final String TAG = "NHOMXX_EmployerShifts";

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        titleView.setText("Quản lý ca làm việc");
        addFilterChip("+ Tạo ca làm", true, v -> openCreateShiftFlow());
        loadItems();
    }

    @Override
    protected void loadItems() {
        showLoading();
        Call<JsonArray> call = ApiClient.getService(this).getEmployerShifts();
        trackCall(call);
        call.enqueue(new Callback<>() {
            @Override
            public void onResponse(@NonNull Call<JsonArray> call, @NonNull Response<JsonArray> response) {
                if (response.code() == 401) {
                    ApiClient.handleUnauthorized(EmployerShiftsActivity.this);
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
                    String workDate = str(obj, "workDate");
                    if (workDate.length() >= 10) {
                        workDate = workDate.substring(0, 10);
                    }
                    String startTime = str(obj, "startTime");
                    String endTime = str(obj, "endTime");
                    int needed = numInt(obj, "neededWorkers");
                    int claimed = numInt(obj, "claimedWorkers");

                    String sub = "Ngày: " + workDate + " · " + startTime + " - " + endTime
                            + "\nĐã nhận: " + claimed + " / " + needed + " người";
                    rows.add(new ReviewAdapter.ReviewRow(id, title, sub, List.of()));
                }
                showRows(rows);
            }

            @Override
            public void onFailure(@NonNull Call<JsonArray> call, @NonNull Throwable t) {
                if (call.isCanceled()) return;
                Log.w(TAG, "Load employer shifts failed", t);
                showError("Không thể tải danh sách ca làm.");
            }
        });
    }

    private void openCreateShiftFlow() {
        ApiClient.getService(this).getMyJobs().enqueue(new Callback<>() {
            @Override
            public void onResponse(@NonNull Call<JsonArray> call, @NonNull Response<JsonArray> response) {
                if (!response.isSuccessful() || response.body() == null) {
                    showToast(ApiClient.extractError(response));
                    return;
                }
                List<Integer> jobIds = new ArrayList<>();
                List<String> jobTitles = new ArrayList<>();
                for (JsonElement elem : response.body()) {
                    if (!elem.isJsonObject()) continue;
                    JsonObject obj = elem.getAsJsonObject();
                    if ("DA_DUYET".equals(str(obj, "status"))) {
                        jobIds.add(numInt(obj, "id"));
                        jobTitles.add(str(obj, "title"));
                    }
                }
                if (jobIds.isEmpty()) {
                    showToast("Cần có ít nhất 1 tin đã được duyệt để tạo ca làm.");
                    return;
                }
                showCreateShiftDialog(jobIds, jobTitles);
            }

            @Override
            public void onFailure(@NonNull Call<JsonArray> call, @NonNull Throwable t) {
                showToast("Không thể tải danh sách tin tuyển dụng.");
            }
        });
    }

    private void showCreateShiftDialog(List<Integer> jobIds, List<String> jobTitles) {
        ScrollView scroll = new ScrollView(this);
        LinearLayout box = new LinearLayout(this);
        box.setOrientation(LinearLayout.VERTICAL);
        int pad = Math.round(16 * getResources().getDisplayMetrics().density);
        box.setPadding(pad, pad / 2, pad, 0);
        scroll.addView(box);

        Spinner jobSpinner = new Spinner(this);
        ArrayAdapter<String> spinnerAdapter = new ArrayAdapter<>(
                this, android.R.layout.simple_spinner_item, jobTitles);
        spinnerAdapter.setDropDownViewResource(android.R.layout.simple_spinner_dropdown_item);
        jobSpinner.setAdapter(spinnerAdapter);
        box.addView(jobSpinner);

        Calendar cal = Calendar.getInstance();
        cal.add(Calendar.DAY_OF_MONTH, 1);
        String tomorrow = new SimpleDateFormat("yyyy-MM-dd", Locale.US).format(cal.getTime());

        EditText dateEt = new EditText(this);
        dateEt.setHint("Ngày làm (YYYY-MM-DD)");
        dateEt.setText(tomorrow);
        box.addView(dateEt);

        EditText startEt = new EditText(this);
        startEt.setHint("Giờ bắt đầu (HH:mm)");
        startEt.setText("08:00");
        box.addView(startEt);

        EditText endEt = new EditText(this);
        endEt.setHint("Giờ kết thúc (HH:mm)");
        endEt.setText("12:00");
        box.addView(endEt);

        EditText neededEt = new EditText(this);
        neededEt.setHint("Số người cần");
        neededEt.setText("2");
        neededEt.setInputType(InputType.TYPE_CLASS_NUMBER);
        box.addView(neededEt);

        AlertDialog dialog = new AlertDialog.Builder(this)
                .setTitle("Tạo ca làm mới")
                .setView(scroll)
                .setNegativeButton("Hủy", null)
                .setPositiveButton("Tạo ca", null)
                .create();

        dialog.setOnShowListener(d -> {
            Button btn = dialog.getButton(AlertDialog.BUTTON_POSITIVE);
            btn.setOnClickListener(v -> {
                String workDate = dateEt.getText().toString().trim();
                String startTime = startEt.getText().toString().trim();
                String endTime = endEt.getText().toString().trim();
                int needed;
                try {
                    needed = Integer.parseInt(neededEt.getText().toString().trim());
                } catch (NumberFormatException ex) {
                    neededEt.setError("Nhập số nguyên dương");
                    return;
                }
                if (!workDate.matches("^\\d{4}-\\d{2}-\\d{2}$")) {
                    dateEt.setError("Định dạng YYYY-MM-DD");
                    return;
                }
                if (!startTime.matches("^\\d{2}:\\d{2}$") || !endTime.matches("^\\d{2}:\\d{2}$")
                        || startTime.compareTo(endTime) >= 0) {
                    endEt.setError("Giờ kết thúc phải sau giờ bắt đầu (HH:mm)");
                    return;
                }
                if (needed < 1) {
                    neededEt.setError("Số người phải >= 1");
                    return;
                }

                btn.setEnabled(false);
                int jobId = jobIds.get(jobSpinner.getSelectedItemPosition());
                JsonObject body = new JsonObject();
                body.addProperty("workDate", workDate);
                body.addProperty("startTime", startTime);
                body.addProperty("endTime", endTime);
                body.addProperty("neededWorkers", needed);

                ApiClient.getService(this).createShift(jobId, body).enqueue(new Callback<>() {
                    @Override
                    public void onResponse(@NonNull Call<JsonObject> call, @NonNull Response<JsonObject> response) {
                        btn.setEnabled(true);
                        if (response.code() == 401) {
                            dialog.dismiss();
                            ApiClient.handleUnauthorized(EmployerShiftsActivity.this);
                            return;
                        }
                        if (!response.isSuccessful()) {
                            showToast(ApiClient.extractError(response));
                            return;
                        }
                        dialog.dismiss();
                        showToast("Đã tạo ca làm thành công.");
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
