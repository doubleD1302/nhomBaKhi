package com.nhomxx.parttime;

import android.content.Intent;
import android.os.Bundle;
import android.view.LayoutInflater;
import android.view.View;
import android.view.ViewGroup;
import android.widget.ImageView;
import android.widget.TextView;

import androidx.annotation.NonNull;
import androidx.recyclerview.widget.RecyclerView;

import com.google.gson.JsonElement;
import com.google.gson.JsonObject;

import java.util.ArrayList;
import java.util.List;

/** Hộp thư thông báo, dùng chung cho nhà tuyển dụng và quản trị viên. */
public class NotificationsActivity extends ReviewActivity {
    private final List<JsonObject> notices = new ArrayList<>();
    private final NoticeAdapter noticeAdapter = new NoticeAdapter();

    @Override protected boolean canOpen(Session session) { return session.isAdmin() || session.isEmployer(); }

    @Override protected void onReady(Bundle state) {
        super.onReady(state);
        titleView.setText("Thông báo");
        recyclerView.setAdapter(noticeAdapter);
        emptyText.setText("Chưa có thông báo");
        loadItems();
    }

    @Override protected void loadItems() {
        load(session.api.getNotices(), items -> {
            notices.clear();
            for (JsonElement item : items) notices.add(item.getAsJsonObject());
            noticeAdapter.notifyDataSetChanged();
            boolean allRead = notices.stream().allMatch(NotificationsActivity::isRead);
            if (allRead) headerAction.setVisibility(View.GONE);
            else setHeaderAction(R.drawable.ic_check, "Đọc hết",
                    () -> send(session.api.readAllNotices(), done -> loadItems()));
            showList(notices.isEmpty());
        });
    }

    /** Màn hình cần mở cho từng loại thông báo. */
    private Intent destination(JsonObject notice) {
        Class<?> screen = switch (str(notice, "type")) {
            case "UNG_TUYEN" -> EmployerApplicationsActivity.class;
            case "CA_LAM" -> EmployerShiftsActivity.class;
            case "BINH_LUAN" -> CommentsActivity.class;
            case "CONG_TY" -> session.isAdmin() ? EmployersActivity.class : EmployerProfileActivity.class;
            case "BAO_CAO" -> ReportsActivity.class;
            case "GAN_CO" -> session.isAdmin() ? ReportsActivity.class : EmployerJobsActivity.class;
            case "LUONG" -> session.isAdmin() ? TimeRecordsActivity.class : WageSheetActivity.class;
            default -> session.isAdmin() ? JobsActivity.class : EmployerJobsActivity.class;
        };
        return new Intent(this, screen)
                .putExtra(CommentsActivity.JOB_ID, numInt(notice, "jobId"))
                .putExtra(ReportsActivity.SHOW_COMMENTS, "GAN_CO".equals(str(notice, "type")));
    }

    private void open(JsonObject notice) {
        if (!isRead(notice)) send(session.api.readNotice(numInt(notice, "id")), done -> { });
        startActivity(destination(notice));
        finish();
    }

    private static boolean isRead(JsonObject notice) { return notice.get("read").getAsBoolean(); }

    private static int icon(String type) {
        return switch (type) {
            case "UNG_TUYEN" -> R.drawable.ic_emp_apps;
            case "CA_LAM" -> R.drawable.ic_emp_shifts;
            case "BINH_LUAN" -> R.drawable.ic_comment;
            case "GAN_CO" -> R.drawable.ic_flag;
            case "LUONG" -> R.drawable.ic_admin_payroll;
            case "CONG_TY" -> R.drawable.ic_admin_employers;
            case "BAO_CAO" -> R.drawable.ic_admin_reports;
            default -> R.drawable.ic_admin_jobs;
        };
    }

    private final class NoticeAdapter extends RecyclerView.Adapter<RecyclerView.ViewHolder> {
        @NonNull @Override public RecyclerView.ViewHolder onCreateViewHolder(@NonNull ViewGroup parent, int type) {
            View view = LayoutInflater.from(parent.getContext()).inflate(R.layout.item_notice, parent, false);
            return new RecyclerView.ViewHolder(view) { };
        }

        @Override public void onBindViewHolder(@NonNull RecyclerView.ViewHolder holder, int position) {
            JsonObject notice = notices.get(position);
            View row = holder.itemView;
            ((ImageView) row.findViewById(R.id.noticeIcon)).setImageResource(icon(str(notice, "type")));
            ((TextView) row.findViewById(R.id.noticeTitle)).setText(str(notice, "title"));
            ((TextView) row.findViewById(R.id.noticeBody)).setText(str(notice, "body"));
            ((TextView) row.findViewById(R.id.noticeTime)).setText(AppUi.timeAgo(str(notice, "createdAt")));
            row.findViewById(R.id.noticeUnread).setVisibility(isRead(notice) ? View.INVISIBLE : View.VISIBLE);
            row.setAlpha(isRead(notice) ? .78f : 1f);
            row.setOnClickListener(v -> open(notice));
        }

        @Override public int getItemCount() { return notices.size(); }
    }
}
