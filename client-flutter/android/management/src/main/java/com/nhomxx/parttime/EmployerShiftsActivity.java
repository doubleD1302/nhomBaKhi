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

import com.google.android.material.dialog.MaterialAlertDialogBuilder;
import com.google.gson.JsonArray;
import com.google.gson.JsonElement;
import com.google.gson.JsonObject;

import java.util.ArrayList;
import java.util.Calendar;
import java.util.List;
import java.util.Locale;
import android.app.DatePickerDialog;
import android.app.TimePickerDialog;

import retrofit2.Call;
import retrofit2.Callback;
import retrofit2.Response;

public class EmployerShiftsActivity extends WeeklyShiftsActivity {
    private static final String TAG = "NHOMXX_EmployerShifts";

    @Override
    protected boolean canOpen(Session session) {
        return session.isEmployer();
    }

    @Override
    protected void onReady(Bundle savedInstanceState) {
        super.onReady(savedInstanceState);
        titleView.setText("Ca làm việc");
        addFilterChip("＋  Tạo ca làm", true, v -> openCreateShiftFlow());
        loadItems();
        if (savedInstanceState==null && getIntent().getBooleanExtra("compose",false)) openCreateShiftFlow();
    }

    @Override
    protected void loadItems() {
        showLoading();
        Call<JsonArray> call = session.api.getEmployerShifts();
        trackCall(call);
        call.enqueue(new Callback<>() {
            @Override
            public void onResponse(@NonNull Call<JsonArray> call, @NonNull Response<JsonArray> response) {
                if (response.code() == 401) return;
                if (!response.isSuccessful() || response.body() == null) {
                    showError(ApiClient.extractError(response));
                    return;
                }
                List<Slot> rows = new ArrayList<>();
                for (JsonElement elem : response.body()) {
                    if (!elem.isJsonObject()) continue;
                    JsonObject obj = elem.getAsJsonObject();
                    int needed = numInt(obj, "neededWorkers");
                    int claimed = numInt(obj, "claimedWorkers");

                    String staffing = claimed + " / " + needed + " người";
                    rows.add(new Slot(obj, "Đã nhận " + staffing, staffing, java.util.Collections.emptyList()));
                }
                showSlots(rows);
            }

            @Override
            public void onFailure(@NonNull Call<JsonArray> call, @NonNull Throwable t) {
                if (call.isCanceled()) return;
                Log.w(TAG, "Load employer shifts failed", t);
                showError("Không thể tải danh sách ca làm.");
            }
        });
    }

    private boolean opening;
    private void openCreateShiftFlow() {
        if (opening) return;
        opening=true;
        session.api.getMyJobs().enqueue(new Callback<>() {
            @Override
            public void onResponse(@NonNull Call<JsonArray> call, @NonNull Response<JsonArray> response) {
                opening=false;
                if (isFinishing() || isDestroyed()) return;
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
                opening=false;
                if (!isDestroyed()) showToast("Không thể tải danh sách tin tuyển dụng.");
            }
        });
    }

    private EditText timeField(LinearLayout box, String label, String value) {
        EditText field = AppUi.addField(box, label);
        field.setText(value);
        field.setFocusable(false);
        field.setOnClickListener(v -> {
            String[] time = field.getText().toString().split(":");
            new TimePickerDialog(this, (picker,h,m) -> {
                field.setText(String.format(Locale.US,"%02d:%02d", h, m));
                field.setError(null);
            }, Integer.parseInt(time[0]),Integer.parseInt(time[1]),true).show();
        });
        return field;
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

        Calendar cal = suggestedDate();
        EditText dateEt = AppUi.addField(box, "Ngày làm");
        dateEt.setText(AppUi.shiftDate(iso(cal)));
        dateEt.setFocusable(false);
        dateEt.setOnClickListener(v -> new DatePickerDialog(this, (picker,year,month,day) -> {
            cal.set(year,month,day);
            dateEt.setText(AppUi.shiftDate(iso(cal)));
        },cal.get(Calendar.YEAR),cal.get(Calendar.MONTH),cal.get(Calendar.DATE)).show());

        EditText startEt = timeField(box, "Bắt đầu", "08:00");
        EditText endEt = timeField(box, "Kết thúc", "12:00");

        EditText neededEt = AppUi.addField(box, "Số người cần");
        neededEt.setText("2");
        neededEt.setInputType(InputType.TYPE_CLASS_NUMBER);

        AlertDialog dialog = new MaterialAlertDialogBuilder(this)
                .setTitle("Tạo ca làm mới")
                .setView(scroll)
                .setNegativeButton("Hủy", null)
                .setPositiveButton("Tạo ca", null)
                .create();

        dialog.setOnShowListener(d -> {
            Button btn = dialog.getButton(AlertDialog.BUTTON_POSITIVE);
            btn.setOnClickListener(v -> {
                String workDate = iso(cal);
                String startTime = startEt.getText().toString().trim();
                String endTime = endEt.getText().toString().trim();
                int needed;
                try {
                    needed = Integer.parseInt(neededEt.getText().toString().trim());
                } catch (NumberFormatException ex) {
                    neededEt.setError("Nhập số nguyên dương");
                    return;
                }
                if (!startTime.matches("^\\d{2}:\\d{2}$") || !endTime.matches("^\\d{2}:\\d{2}$")
                        || startTime.compareTo(endTime) >= 0) {
                    endEt.setError("Giờ kết thúc phải sau giờ bắt đầu (HH:mm)");
                    return;
                }
                Calendar end=(Calendar)cal.clone();
                end.set(Calendar.HOUR_OF_DAY,Integer.parseInt(endTime.substring(0,2)));
                end.set(Calendar.MINUTE,Integer.parseInt(endTime.substring(3)));
                end.set(Calendar.SECOND,0);
                end.set(Calendar.MILLISECOND,0);
                if (end.getTimeInMillis()<=System.currentTimeMillis()) {
                    showToast("Chọn một ca chưa kết thúc");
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

                session.api.createShift(jobId, body).enqueue(new Callback<>() {
                    @Override
                    public void onResponse(@NonNull Call<JsonObject> call, @NonNull Response<JsonObject> response) {
                        btn.setEnabled(true);
                        if (response.code() == 401) {
                            dialog.dismiss();
                            return;
                        }
                        if (!response.isSuccessful()) {
                            showToast(ApiClient.extractError(response));
                            return;
                        }
                        dialog.dismiss();
                        focusDay(cal);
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
