package com.nhomxx.parttime;

import android.os.Bundle;
import android.util.Log;
import android.widget.TextView;

import androidx.annotation.NonNull;
import androidx.appcompat.app.AppCompatActivity;

import com.google.gson.JsonArray;
import com.google.gson.JsonElement;
import com.google.gson.JsonObject;

import java.util.ArrayList;
import java.util.List;

import retrofit2.Call;
import retrofit2.Callback;
import retrofit2.Response;

public class AnalyticsActivity extends AppCompatActivity {
    private static final String TAG = "NHOMXX_Analytics";

    private CategoryChartView chartView;
    private TextView summaryView;
    private TextView statTotalJobs;
    private TextView statAvgWage;
    private TextView statRemovedJobs;
    private Call<JsonObject> activeCall;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        if (!new Session(this).isLoggedIn()) {
            ApiClient.handleUnauthorized(this);
            return;
        }
        setContentView(R.layout.activity_analytics);

        chartView = findViewById(R.id.jobsChart);
        summaryView = findViewById(R.id.analyticsSummary);
        statTotalJobs = findViewById(R.id.statTotalJobs);
        statAvgWage = findViewById(R.id.statAvgWage);
        statRemovedJobs = findViewById(R.id.statRemovedJobs);
        findViewById(R.id.analyticsBackButton).setOnClickListener(v -> finish());
        loadAnalytics();
    }

    @Override
    protected void onDestroy() {
        if (activeCall != null) {
            activeCall.cancel();
        }
        super.onDestroy();
    }

    private void loadAnalytics() {
        summaryView.setText("Đang tải báo cáo...");
        activeCall = ApiClient.getService(this).getAdminAnalytics();
        activeCall.enqueue(new Callback<>() {
            @Override
            public void onResponse(@NonNull Call<JsonObject> call, @NonNull Response<JsonObject> response) {
                if (response.code() == 401) {
                    ApiClient.handleUnauthorized(AnalyticsActivity.this);
                    return;
                }
                if (!response.isSuccessful() || response.body() == null) {
                    summaryView.setText(ApiClient.extractError(response));
                    return;
                }
                JsonArray arr = response.body().has("categories") && response.body().get("categories").isJsonArray()
                        ? response.body().getAsJsonArray("categories")
                        : new JsonArray();

                List<CategoryChartView.BarEntry> bars = new ArrayList<>();
                StringBuilder summary = new StringBuilder();
                int totalJobs = 0;
                int totalRemoved = 0;
                long wageSum = 0;
                int wageCategories = 0;

                for (JsonElement elem : arr) {
                    if (!elem.isJsonObject()) continue;
                    JsonObject obj = elem.getAsJsonObject();
                    String category = obj.has("category") ? obj.get("category").getAsString() : "";
                    int jobCount = obj.has("jobCount") ? obj.get("jobCount").getAsInt() : 0;
                    int avgWage = obj.has("averageWage") ? obj.get("averageWage").getAsInt() : 0;
                    int removed = obj.has("removedOrRejected") ? obj.get("removedOrRejected").getAsInt() : 0;

                    totalJobs += jobCount;
                    totalRemoved += removed;
                    if (avgWage > 0) {
                        wageSum += avgWage;
                        wageCategories++;
                    }

                    bars.add(new CategoryChartView.BarEntry(category, jobCount));
                    summary.append("• ").append(category)
                            .append(": ").append(jobCount).append(" tin · Lương TB ")
                            .append(String.format("%,d đ/giờ", avgWage).replace(',', '.'))
                            .append(" · Gỡ/từ chối: ").append(removed)
                            .append("\n\n");
                }
                int overallAvg = wageCategories > 0 ? (int) (wageSum / wageCategories) : 0;
                statTotalJobs.setText(String.valueOf(totalJobs));
                statAvgWage.setText(String.format("%,d đ", overallAvg).replace(',', '.'));
                statRemovedJobs.setText(String.valueOf(totalRemoved));
                chartView.setEntries(bars);
                summaryView.setText(summary.length() == 0
                        ? "Chưa có dữ liệu nhóm việc."
                        : summary.toString().trim());
            }

            @Override
            public void onFailure(@NonNull Call<JsonObject> call, @NonNull Throwable t) {
                if (call.isCanceled()) return;
                Log.w(TAG, "Load analytics failed", t);
                summaryView.setText("Không thể tải báo cáo thống kê. Kiểm tra kết nối mạng.");
            }
        });
    }
}
