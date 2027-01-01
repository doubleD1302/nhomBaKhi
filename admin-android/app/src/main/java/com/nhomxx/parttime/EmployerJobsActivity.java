package com.nhomxx.parttime;

import android.content.Intent;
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

    @Override
    protected boolean canOpen(Session session) {
        return session.isEmployer();
    }

    @Override
    protected void onReady(Bundle savedInstanceState) {
        super.onReady(savedInstanceState);
        titleView.setText("Tin của tôi");
        emptyText.setText("Chưa có tin nào. Bấm Đăng tin để bắt đầu.");
        setHeaderAction(R.drawable.ic_add, "Đăng tin", this::openCreateJobFlow);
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
        load(session.api.getMyJobs(), data -> {
            List<ReviewAdapter.Row> rows = new ArrayList<>();
            for (JsonElement item : data) rows.add(row(item.getAsJsonObject()));
            showRows(rows);
        });
    }

    private ReviewAdapter.Row row(JsonObject job) {
        int id = numInt(job, "id"), questions = numInt(job, "commentCount");
        String status = str(job, "status"), flag = str(job, "flagReason"), reason = str(job, "rejectionReason");
        String photo = coverKey(id);
        ReviewAdapter.Row row = new ReviewAdapter.Row(id, str(job, "title"), formatVnd(numInt(job, "hourlyWage"))
                + "/giờ  ·  " + numInt(job, "applicationCount") + " đơn", status);
        row.shifts = job.getAsJsonArray("shifts");
        row.cover = view -> photos.bind(view, photo, 0);
        if (!flag.isEmpty()) row.flag = "Bị gắn cờ: " + flag;
        else if (!reason.isEmpty()) row.flag = reason;

        if ("DA_DUYET".equals(status)) {
            row.menu(R.drawable.ic_comment, questions == 0 ? "Hỏi đáp" : "Hỏi đáp (" + questions + ")",
                    () -> startActivity(new Intent(this, CommentsActivity.class).putExtra(CommentsActivity.JOB_ID, id)));
        }
        if ("DA_DUYET".equals(status) || "CHO_DUYET".equals(status)) {
            row.menu(R.drawable.ic_add, "Thêm ca", () -> {
                startActivity(new Intent(this, EmployerShiftsActivity.class)
                        .putExtra("compose", true).putExtra(CommentsActivity.JOB_ID, id));
                finish();
            });
        }
        if (!"DA_GO".equals(status)) {
            row.menu(R.drawable.ic_photo, "Ảnh tin",
                    () -> photos.edit(photo, "Ảnh tin tuyển dụng", 1024, adapter::notifyDataSetChanged));
        }
        return row;
    }

    private void openCreateJobFlow() {
        if (editor != null) return;
        send(session.api.getCategories(), data -> {
            List<Integer> ids = new ArrayList<>();
            List<String> names = new ArrayList<>();
            for (JsonElement item : data) {
                ids.add(numInt(item.getAsJsonObject(), "id"));
                names.add(str(item.getAsJsonObject(), "name"));
            }
            if (ids.isEmpty()) showToast("Chưa có nhóm việc nào trên hệ thống.");
            else if (editor == null) editor = new JobEditor(this, ids, names);
        });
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
