package com.nhomxx.parttime;

import android.content.res.ColorStateList;
import android.view.LayoutInflater;
import android.view.View;
import android.view.ViewGroup;
import android.widget.LinearLayout;
import android.widget.TextView;

import androidx.annotation.NonNull;
import androidx.recyclerview.widget.RecyclerView;

import com.google.android.material.button.MaterialButton;

import java.util.ArrayList;
import java.util.List;

public class ReviewAdapter extends RecyclerView.Adapter<ReviewAdapter.ViewHolder> {

    public static class ActionSpec {
        public final String label;
        public final int color;
        public final Runnable onClick;

        public ActionSpec(String label, int color, Runnable onClick) {
            this.label = label;
            this.color = color;
            this.onClick = onClick;
        }
    }

    public static class ReviewRow {
        public final int id;
        public final String title;
        public final String subtitle;
        public final List<ActionSpec> actions;

        public ReviewRow(int id, String title, String subtitle, List<ActionSpec> actions) {
            this.id = id;
            this.title = title;
            this.subtitle = subtitle;
            this.actions = actions;
        }
    }

    private final List<ReviewRow> rows = new ArrayList<>();

    public void setRows(List<ReviewRow> nextRows) {
        rows.clear();
        if (nextRows != null) {
            rows.addAll(nextRows);
        }
        notifyDataSetChanged();
    }

    @NonNull
    @Override
    public ViewHolder onCreateViewHolder(@NonNull ViewGroup parent, int viewType) {
        View view = LayoutInflater.from(parent.getContext())
                .inflate(R.layout.item_review, parent, false);
        return new ViewHolder(view);
    }

    @Override
    public void onBindViewHolder(@NonNull ViewHolder holder, int position) {
        ReviewRow row = rows.get(position);
        holder.title.setText(row.title);
        holder.subtitle.setText(row.subtitle);
        holder.actionsLayout.removeAllViews();

        if (row.actions == null || row.actions.isEmpty()) {
            holder.actionsLayout.setVisibility(View.GONE);
            return;
        }

        holder.actionsLayout.setVisibility(View.VISIBLE);
        float density = holder.itemView.getResources().getDisplayMetrics().density;
        int marginStart = Math.round(8 * density);

        for (ActionSpec spec : row.actions) {
            MaterialButton btn = new MaterialButton(holder.itemView.getContext());
            btn.setText(spec.label);
            btn.setAllCaps(false);
            btn.setTextColor(0xFFFFFFFF);
            btn.setBackgroundTintList(ColorStateList.valueOf(spec.color));
            LinearLayout.LayoutParams params = new LinearLayout.LayoutParams(
                    LinearLayout.LayoutParams.WRAP_CONTENT,
                    LinearLayout.LayoutParams.WRAP_CONTENT);
            params.setMarginStart(marginStart);
            btn.setLayoutParams(params);
            btn.setOnClickListener(v -> spec.onClick.run());
            holder.actionsLayout.addView(btn);
        }
    }

    @Override
    public int getItemCount() {
        return rows.size();
    }

    static class ViewHolder extends RecyclerView.ViewHolder {
        final TextView title;
        final TextView subtitle;
        final LinearLayout actionsLayout;

        ViewHolder(@NonNull View itemView) {
            super(itemView);
            title = itemView.findViewById(R.id.itemTitle);
            subtitle = itemView.findViewById(R.id.itemSubtitle);
            actionsLayout = itemView.findViewById(R.id.itemActions);
        }
    }
}
