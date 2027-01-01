package com.nhomxx.parttime;

import android.view.LayoutInflater;
import android.view.View;
import android.view.ViewGroup;
import android.widget.ImageView;
import android.widget.LinearLayout;
import android.widget.TextView;

import androidx.annotation.NonNull;
import androidx.recyclerview.widget.RecyclerView;

import com.google.android.material.button.MaterialButton;
import com.google.gson.JsonArray;

import java.util.ArrayList;
import java.util.List;
import java.util.function.Consumer;

/**
 * Thẻ dùng chung cho mọi danh sách. Trên thẻ chỉ có một nút chính.
 * Các việc khác nằm trong bảng mở ra khi bấm vào thẻ hoặc nút "⋯".
 */
final class ReviewAdapter extends RecyclerView.Adapter<ReviewAdapter.Card> {

    static final class Action {
        final int icon;
        final String label;
        final boolean danger;
        final Runnable run;

        private Action(int icon, String label, boolean danger, Runnable run) {
            this.icon = icon;
            this.label = label;
            this.danger = danger;
            this.run = run;
        }
    }

    static final class Row {
        final int id;
        final String title, subtitle, status;
        /** Dòng nhỏ phía trên tiêu đề, ví dụ "T2 · 4/1". */
        String day = "";
        /** Chữ nổi bật bên phải tiêu đề, thường là số tiền. */
        String trailing = "";
        /** Cảnh báo: lý do gắn cờ hoặc vi phạm. */
        String flag = "";
        /** Chỉ hiện trong bảng chi tiết. */
        String details = "";
        /** Lịch của tin hoặc các ca ứng viên đã chọn. Null là không hiện. */
        JsonArray shifts;
        String scheduleHeading = "Lịch làm";
        Consumer<ImageView> cover;
        /** Bấm vào thẻ thì mở màn hình này thay cho bảng chi tiết. */
        Runnable open;
        private Action primary;
        private final List<Action> menu = new ArrayList<>();

        Row(int id, String title, String subtitle, String status) {
            this.id = id;
            this.title = title;
            this.subtitle = subtitle;
            this.status = status;
        }

        /** Nút duy nhất hiện trên thẻ. */
        Row primary(String label, Runnable run) {
            primary = new Action(0, label, false, run);
            return this;
        }

        Row menu(int icon, String label, Runnable run) {
            menu.add(new Action(icon, label, false, run));
            return this;
        }

        Row danger(int icon, String label, Runnable run) {
            menu.add(new Action(icon, label, true, run));
            return this;
        }
    }

    private final ManagementActivity host;
    private final List<Row> rows = new ArrayList<>();

    ReviewAdapter(ManagementActivity host) { this.host = host; }

    void setRows(List<Row> next) {
        rows.clear();
        rows.addAll(next);
        notifyDataSetChanged();
    }

    @NonNull @Override public Card onCreateViewHolder(@NonNull ViewGroup parent, int type) {
        return new Card(LayoutInflater.from(parent.getContext()).inflate(R.layout.item_review, parent, false));
    }

    @Override public int getItemCount() { return rows.size(); }

    @Override public void onBindViewHolder(@NonNull Card card, int position) {
        Row row = rows.get(position);
        card.cover.setTag(null);
        card.cover.setVisibility(View.GONE);
        if (row.cover != null) row.cover.accept(card.cover);
        show(card.day, row.day);
        show(card.title, row.title);
        show(card.subtitle, row.subtitle);
        show(card.trailing, row.trailing);
        show(card.schedule, SchedulePanel.summary(row.shifts));
        show(card.flag, row.flag);
        AppUi.showStatus(card.status, row.status);
        card.action.setVisibility(row.primary == null ? View.GONE : View.VISIBLE);
        if (row.primary != null) {
            card.action.setText(row.primary.label);
            card.action.setOnClickListener(v -> row.primary.run.run());
        }
        card.footer.setVisibility(row.primary == null && row.status.isEmpty() ? View.GONE : View.VISIBLE);

        Runnable open = row.open != null ? row.open : () -> showDetails(row);
        card.itemView.setOnClickListener(v -> open.run());
        card.more.setVisibility(row.menu.isEmpty() ? View.GONE : View.VISIBLE);
        card.more.setOnClickListener(v -> showDetails(row));
    }

    private void showDetails(Row row) {
        Sheet sheet = new Sheet(host, row.title).note(row.subtitle + (row.details.isEmpty() ? "" : "\n" + row.details));
        if (!row.flag.isEmpty()) {
            TextView flag = (TextView) LayoutInflater.from(host).inflate(R.layout.flag_banner_view, null);
            flag.setText(row.flag);
            sheet.add(flag, 12);
        }
        if (row.shifts != null) {
            LinearLayout panel = new LinearLayout(host);
            SchedulePanel.show(panel, row.scheduleHeading, row.shifts);
            sheet.add(panel, 12);
        }
        if (!row.menu.isEmpty()) sheet.add(new View(host), 6);
        for (Action action : row.menu) sheet.option(action.icon, action.label, action.danger, action.run);
        if (row.primary != null) {
            sheet.button(row.primary.label, false, () -> {
                row.primary.run.run();
                return true;
            });
        }
        sheet.show();
    }

    private static void show(TextView view, String text) {
        view.setVisibility(text.isEmpty() ? View.GONE : View.VISIBLE);
        view.setText(text);
    }

    static final class Card extends RecyclerView.ViewHolder {
        final ImageView cover, more;
        final TextView day, title, subtitle, trailing, schedule, flag, status;
        final View footer;
        final MaterialButton action;

        Card(@NonNull View view) {
            super(view);
            cover = view.findViewById(R.id.itemCover);
            more = view.findViewById(R.id.itemMore);
            day = view.findViewById(R.id.itemDay);
            title = view.findViewById(R.id.itemTitle);
            subtitle = view.findViewById(R.id.itemSubtitle);
            trailing = view.findViewById(R.id.itemTrailing);
            schedule = view.findViewById(R.id.itemSchedule);
            flag = view.findViewById(R.id.itemFlag);
            status = view.findViewById(R.id.itemStatus);
            footer = view.findViewById(R.id.itemFooter);
            action = view.findViewById(R.id.itemAction);
        }
    }
}
