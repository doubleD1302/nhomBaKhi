package com.nhomxx.parttime;

import android.os.Bundle;
import android.Manifest;
import androidx.activity.OnBackPressedCallback;
import androidx.activity.result.ActivityResultLauncher;
import androidx.activity.result.contract.ActivityResultContracts;
import android.util.Log;
import androidx.annotation.NonNull;
import com.google.gson.JsonArray;
import com.google.gson.JsonElement;
import com.google.gson.JsonObject;

import java.util.ArrayList;
import java.util.List;

import retrofit2.Call;
import retrofit2.Callback;
import retrofit2.Response;

public class EmployerJobsActivity extends ReviewActivity {
    private JobEditor editor;
    private final ActivityResultLauncher<String[]> location = registerForActivityResult(
            new ActivityResultContracts.RequestMultiplePermissions(), permissions -> {
                if (editor != null) editor.permissionResult();
            });
    void askLocation() {
        location.launch(new String[]{Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION});
    }

    String coverKey(int id) { return "job:" + session.getEmail() + ":" + id; }

    private static final String TAG = "NHOMXX_EmployerJobs";

    @Override
    protected int itemIcon() {
        return R.drawable.ic_admin_jobs;
    }

    @Override
    protected boolean canOpen(Session session) {
        return session.isEmployer();
    }

    @Override
    protected void onReady(Bundle savedInstanceState) {
        super.onReady(savedInstanceState);
        titleView.setText("Tin của tôi");
        addFilterChip("＋  Đăng tin", true, v -> openCreateJobFlow());
        getOnBackPressedDispatcher().addCallback(this,new OnBackPressedCallback(true) {
            @Override public void handleOnBackPressed() {
                if (editor == null) finish();
                else editor.back();
            }
        });
        if (savedInstanceState==null && getIntent().getBooleanExtra("compose",false)) openCreateJobFlow();
        loadItems();
    }

    @Override
    protected void loadItems() {
        showLoading();
        Call<JsonArray> call = session.api.getMyJobs();
        trackCall(call);
        call.enqueue(new Callback<>() {
            @Override
            public void onResponse(@NonNull Call<JsonArray> call, @NonNull Response<JsonArray> response) {
                if (response.code() == 401) return;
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
                    String reason = str(obj, "rejectionReason");

                    StringBuilder sub = new StringBuilder();
                    String createdAt = str(obj, "createdAt");
                    if (!createdAt.isEmpty()) sub.append(AppUi.localTimestamp(createdAt)).append("\n");
                    sub.append("Mã tin: #").append(id);
                    if (!reason.isEmpty()) sub.append("\nLý do từ chối/gỡ: ").append(reason);

                    String key = coverKey(id);
                    ReviewAdapter.ActionSpec photo = new ReviewAdapter.ActionSpec("Ảnh tin tuyển dụng", false,
                            () -> photos.edit(key,"Ảnh tin tuyển dụng",1024,adapter::notifyDataSetChanged));
                    ReviewAdapter.ReviewRow row = new ReviewAdapter.ReviewRow(id,title,sub.toString(),
                            str(obj,"status"),java.util.Collections.singletonList(photo));
                    row.cover = view -> photos.bind(view,key,0);
                    rows.add(row);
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

    private boolean loadingForm;
    private void openCreateJobFlow() {
        if (loadingForm || editor!=null) return;
        loadingForm=true;
        filterContainer.getChildAt(0).setEnabled(false);
        ((android.widget.Button)filterContainer.getChildAt(0)).setText("Đang mở…");
        session.api.getCategories().enqueue(new Callback<>() {
            @Override
            public void onResponse(@NonNull Call<JsonArray> call, @NonNull Response<JsonArray> response) {
                if (isFinishing() || isDestroyed()) return;
                formReady();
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
                editor=new JobEditor(EmployerJobsActivity.this,catIds,catNames);
            }

            @Override
            public void onFailure(@NonNull Call<JsonArray> call, @NonNull Throwable t) {
                if (isFinishing() || isDestroyed()) return;
                formReady();
                showToast("Không thể tải danh sách nhóm việc.");
            }
        });
    }

    private void formReady() {
        loadingForm=false;
        filterContainer.getChildAt(0).setEnabled(true);
        ((android.widget.Button)filterContainer.getChildAt(0)).setText("＋  Đăng tin");
    }

    void closeForm(boolean refresh) {
        if (editor==null) return;
        editor.close();
        editor=null;
        if (refresh) loadItems();
    }

    void beforeLeaving(Runnable navigate) {
        if (editor==null) navigate.run();
        else editor.leave(navigate);
    }

    @Override protected void onDestroy() {
        if (editor!=null) editor.close();
        super.onDestroy();
    }
}
