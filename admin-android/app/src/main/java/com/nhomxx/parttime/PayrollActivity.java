package com.nhomxx.parttime;

import android.os.Bundle;
import android.util.Log;
import android.view.View;
import android.widget.Button;
import android.widget.ProgressBar;
import android.widget.TextView;
import android.widget.Toast;

import androidx.annotation.NonNull;
import androidx.appcompat.app.AppCompatActivity;
import androidx.recyclerview.widget.LinearLayoutManager;
import androidx.recyclerview.widget.RecyclerView;

import com.google.android.material.textfield.TextInputEditText;
import com.google.android.material.dialog.MaterialAlertDialogBuilder;
import com.google.gson.JsonArray;
import com.google.gson.JsonElement;
import com.google.gson.JsonObject;

import java.util.ArrayList;
import java.util.Calendar;
import java.util.List;
import java.util.Locale;

import retrofit2.Call;
import retrofit2.Callback;
import retrofit2.Response;

public class PayrollActivity extends AppCompatActivity {
    private static final String TAG = "NHOMXX_Payroll";
    private static final String STATE_PERIOD = "state_period";

    private TextInputEditText periodInput;
    private Button calculateButton;
    private ProgressBar progressBar;
    private TextView errorView;
    private PayrollAdapter adapter;
    private Call<JsonObject> activeCall;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        if (!new Session(this).isLoggedIn()) {
            ApiClient.handleUnauthorized(this);
            return;
        }
        AppUi.showScreen(this, R.layout.activity_payroll);

        periodInput = findViewById(R.id.payrollPeriod);
        calculateButton = findViewById(R.id.calculatePayrollButton);
        progressBar = findViewById(R.id.payrollProgress);
        errorView = findViewById(R.id.payrollError);
        findViewById(R.id.payrollBackButton).setOnClickListener(v -> finish());
        RecyclerView recyclerView = findViewById(R.id.payrollList);

        adapter = new PayrollAdapter(this::confirmApprovePayroll);
        recyclerView.setLayoutManager(new LinearLayoutManager(this));
        recyclerView.setAdapter(adapter);

        String defaultPeriod = currentMonthPeriod();
        if (savedInstanceState != null) {
            periodInput.setText(savedInstanceState.getString(STATE_PERIOD, defaultPeriod));
        } else {
            periodInput.setText(defaultPeriod);
        }

        findViewById(R.id.payrollRefreshButton).setOnClickListener(v -> {
            if (validPeriodOrNull() != null) loadPayroll();
        });
        calculateButton.setOnClickListener(v -> calculatePayroll());
        loadPayroll();
    }

    @Override
    protected void onSaveInstanceState(@NonNull Bundle outState) {
        super.onSaveInstanceState(outState);
        if (periodInput != null && periodInput.getText() != null) {
            outState.putString(STATE_PERIOD, periodInput.getText().toString());
        }
    }

    @Override
    protected void onDestroy() {
        if (activeCall != null) {
            activeCall.cancel();
        }
        super.onDestroy();
    }

    private String currentMonthPeriod() {
        Calendar cal = Calendar.getInstance();
        return String.format(Locale.US, "%04d-%02d",
                cal.get(Calendar.YEAR),
                cal.get(Calendar.MONTH) + 1);
    }

    private String validPeriodOrNull() {
        String period = periodInput.getText() == null ? "" : periodInput.getText().toString().trim();
        if (!period.matches("^\\d{4}-(0[1-9]|1[0-2])$")) {
            periodInput.setError("Định dạng kỳ lương phải là YYYY-MM");
            periodInput.requestFocus();
            return null;
        }
        return period;
    }

    private void loadPayroll() {
        String period = periodInput.getText() == null ? "" : periodInput.getText().toString().trim();
        String queryPeriod = period.matches("^\\d{4}-(0[1-9]|1[0-2])$") ? period : null;

        progressBar.setVisibility(View.VISIBLE);
        errorView.setText("");

        if (activeCall != null) activeCall.cancel();
        activeCall = ApiClient.getService(this).getAdminPayroll(queryPeriod);
        activeCall.enqueue(new Callback<>() {
            @Override
            public void onResponse(@NonNull Call<JsonObject> call, @NonNull Response<JsonObject> response) {
                progressBar.setVisibility(View.GONE);
                if (response.code() == 401) {
                    ApiClient.handleUnauthorized(PayrollActivity.this);
                    return;
                }
                if (!response.isSuccessful() || response.body() == null) {
                    errorView.setText(ApiClient.extractError(response));
                    return;
                }
                JsonArray arr = response.body().has("payroll") && response.body().get("payroll").isJsonArray()
                        ? response.body().getAsJsonArray("payroll")
                        : new JsonArray();

                List<PayrollAdapter.PayrollRow> rows = new ArrayList<>();
                for (JsonElement elem : arr) {
                    if (!elem.isJsonObject()) continue;
                    JsonObject obj = elem.getAsJsonObject();
                    int id = getInt(obj, "id");
                    String studentName = getStr(obj, "studentName");
                    String company = getStr(obj, "company");
                    String p = getStr(obj, "period");
                    String totalHours = getStr(obj, "totalHours");
                    long totalAmount = getLong(obj, "totalAmount");
                    String status = getStr(obj, "status");

                    String title = studentName + " · " + company;
                    String details = "Kỳ " + p + "  ·  " + totalHours + " giờ";
                    String amount = String.format(Locale.US, "%,d đ", totalAmount).replace(',', '.');
                    rows.add(new PayrollAdapter.PayrollRow(id, title, details, amount, status));
                }
                adapter.setRows(rows);
                if (rows.isEmpty()) {
                    errorView.setText("Chưa có bảng lương nào trong kỳ này. Nhấn \"Tính kỳ lương\" để tổng hợp.");
                }
            }

            @Override
            public void onFailure(@NonNull Call<JsonObject> call, @NonNull Throwable t) {
                if (call.isCanceled()) return;
                Log.w(TAG, "Load payroll failed", t);
                progressBar.setVisibility(View.GONE);
                errorView.setText("Không thể tải bảng lương. Kiểm tra kết nối mạng.");
            }
        });
    }

    private void calculatePayroll() {
        String period = validPeriodOrNull();
        if (period == null) return;

        progressBar.setVisibility(View.VISIBLE);
        calculateButton.setEnabled(false);
        errorView.setText("");

        JsonObject body = new JsonObject();
        body.addProperty("period", period);
        ApiClient.getService(this).calculatePayroll(body).enqueue(new Callback<>() {
            @Override
            public void onResponse(@NonNull Call<JsonObject> call, @NonNull Response<JsonObject> response) {
                progressBar.setVisibility(View.GONE);
                calculateButton.setEnabled(true);
                if (response.code() == 401) {
                    ApiClient.handleUnauthorized(PayrollActivity.this);
                    return;
                }
                if (!response.isSuccessful()) {
                    errorView.setText(ApiClient.extractError(response));
                    return;
                }
                Toast.makeText(PayrollActivity.this, "Đã tính bảng lương kỳ " + period, Toast.LENGTH_SHORT).show();
                loadPayroll();
            }

            @Override
            public void onFailure(@NonNull Call<JsonObject> call, @NonNull Throwable t) {
                progressBar.setVisibility(View.GONE);
                calculateButton.setEnabled(true);
                errorView.setText("Không thể kết nối máy chủ.");
            }
        });
    }

    private void confirmApprovePayroll(int payrollId) {
        new MaterialAlertDialogBuilder(this)
                .setTitle("Duyệt chi trả")
                .setMessage("Xác nhận duyệt bảng lương #" + payrollId + "?")
                .setNegativeButton("Hủy", null)
                .setPositiveButton("Duyệt", (dialog, which) -> approvePayroll(payrollId))
                .show();
    }

    private void approvePayroll(int payrollId) {
        ApiClient.getService(this).approvePayroll(payrollId).enqueue(new Callback<>() {
            @Override
            public void onResponse(@NonNull Call<JsonObject> call, @NonNull Response<JsonObject> response) {
                if (response.code() == 401) {
                    ApiClient.handleUnauthorized(PayrollActivity.this);
                    return;
                }
                if (!response.isSuccessful()) {
                    Toast.makeText(PayrollActivity.this, ApiClient.extractError(response), Toast.LENGTH_LONG).show();
                    return;
                }
                Toast.makeText(PayrollActivity.this, "Đã duyệt chi trả bảng lương.", Toast.LENGTH_SHORT).show();
                loadPayroll();
            }

            @Override
            public void onFailure(@NonNull Call<JsonObject> call, @NonNull Throwable t) {
                Toast.makeText(PayrollActivity.this, "Không thể kết nối máy chủ.", Toast.LENGTH_SHORT).show();
            }
        });
    }

    private static String getStr(JsonObject obj, String key) {
        return obj.has(key) && !obj.get(key).isJsonNull() ? obj.get(key).getAsString() : "";
    }

    private static int getInt(JsonObject obj, String key) {
        if (obj.has(key) && !obj.get(key).isJsonNull()) {
            try {
                return obj.get(key).getAsInt();
            } catch (Exception ignored) {
            }
        }
        return 0;
    }

    private static long getLong(JsonObject obj, String key) {
        if (obj.has(key) && !obj.get(key).isJsonNull()) {
            try {
                return Long.parseLong(obj.get(key).getAsString());
            } catch (Exception ignored) {
                try {
                    return obj.get(key).getAsLong();
                } catch (Exception ignored2) {
                }
            }
        }
        return 0;
    }
}
