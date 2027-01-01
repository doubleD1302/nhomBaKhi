package com.nhomxx.parttime;

import android.content.Intent;
import android.os.Bundle;
import android.widget.ArrayAdapter;
import android.widget.Spinner;

import com.google.gson.JsonElement;
import com.google.gson.JsonObject;

import java.util.ArrayList;
import java.util.Calendar;
import java.util.List;

/** Lịch ca theo tuần. Bấm vào một ca để xem ai đã vào, ra lúc nào. */
public class EmployerShiftsActivity extends WeeklyShiftsActivity {
    private boolean openedOnce;

    @Override protected boolean canOpen(Session session) { return session.isEmployer(); }

    @Override protected void onReady(Bundle state) {
        super.onReady(state);
        titleView.setText("Ca làm");
        setHeaderAction(R.drawable.ic_add, "Thêm ca", this::addShift);
        loadItems();
        if (state == null && getIntent().getBooleanExtra("compose", false)) addShift();
    }

    /** Quay lại từ bảng chấm công thì số liệu có thể đã đổi. */
    @Override protected void onResume() {
        super.onResume();
        if (openedOnce && session != null) loadItems();
        openedOnce = true;
    }

    @Override protected void loadItems() {
        load(session.api.getEmployerShifts(), data -> {
            List<Slot> slots = new ArrayList<>();
            for (JsonElement item : data) slots.add(slot(item.getAsJsonObject()));
            showSlots(slots);
        });
    }

    private Slot slot(JsonObject shift) {
        int id = numInt(shift, "id"), needed = numInt(shift, "neededWorkers"), claimed = numInt(shift, "claimedWorkers");
        int arrived = numInt(shift, "checkedInWorkers"), violations = numInt(shift, "violationCount");
        Slot slot = new Slot(shift, arrived > 0 ? "Đã vào ca " + arrived + "/" + claimed : "",
                claimed >= needed ? AppUi.FULL : claimed + "/" + needed + " người");
        if (violations > 0) slot.row.flag = violations + " vi phạm cần xem";
        slot.row.open = () -> startActivity(new Intent(this, ShiftAttendanceActivity.class)
                .putExtra(ShiftAttendanceActivity.SHIFT_ID, id));
        if (shift.get("canDelete").getAsBoolean()) {
            slot.row.danger(R.drawable.ic_trash, "Xóa ca", () -> Sheet.confirm(this, "Xóa ca này?",
                    "Chưa có ai nhận ca nên bạn có thể xóa.", "Xóa ca", true,
                    () -> send(session.api.deleteShift(numInt(shift, "jobId"), id), done -> loadItems())));
        }
        return slot;
    }

    private void addShift() {
        send(session.api.getMyJobs(), data -> {
            List<Integer> ids = new ArrayList<>();
            List<String> titles = new ArrayList<>();
            for (JsonElement item : data) {
                JsonObject job = item.getAsJsonObject();
                if (!"DA_DUYET".equals(str(job, "status")) && !"CHO_DUYET".equals(str(job, "status"))) continue;
                ids.add(numInt(job, "id"));
                titles.add(str(job, "title"));
            }
            if (ids.isEmpty()) showToast("Hãy đăng tin trước. Lịch làm được nhập ngay trong lúc đăng.");
            else chooseJobAndAdd(ids, titles);
        });
    }

    private void chooseJobAndAdd(List<Integer> ids, List<String> titles) {
        Spinner job = new Spinner(this);
        ArrayAdapter<String> names = new ArrayAdapter<>(this, R.layout.wrapping_option, titles);
        names.setDropDownViewResource(R.layout.wrapping_option);
        job.setAdapter(names);
        job.setSelection(Math.max(0, ids.indexOf(getIntent().getIntExtra(CommentsActivity.JOB_ID, 0))));
        ShiftForm.show(this, suggestedDate(), job, 2, false, (day, shifts, sheet) ->
                send(session.api.createShift(ids.get(job.getSelectedItemPosition()), shifts.get(0)), done -> {
                    sheet.dismiss();
                    focusDay(day);
                    showToast("Đã thêm ca làm");
                    loadItems();
                }));
    }

}
