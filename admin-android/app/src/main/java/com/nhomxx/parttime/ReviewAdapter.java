package com.nhomxx.parttime;

import android.content.res.ColorStateList;
import android.view.LayoutInflater;
import android.view.View;
import android.view.ViewGroup;
import android.widget.ImageView;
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
        public final boolean destructive;
        public final Runnable onClick;

        public ActionSpec(String label, boolean destructive, Runnable onClick) {
            this.label = label;
            this.destructive = destructive;
            this.onClick = onClick;
        }
    }

    public static class ReviewRow {
        public final int id;
        public final String title;
        public final String subtitle;
        public final String status;
        public final List<ActionSpec> actions;

        public ReviewRow(int id, String title, String subtitle, String status, List<ActionSpec> actions) {
            this.id = id;
            this.title = title;
            this.subtitle = subtitle;
            this.status = status;
            this.actions = actions;
        }
    }

    private final List<ReviewRow> rows = new ArrayList<>();
    private final int itemIcon;

    ReviewAdapter(int itemIcon) {
        this.itemIcon = itemIcon;
    }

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
                .inflate(itemIcon == 0 ? R.layout.item_review : R.layout.item_employer, parent, false);
        if (itemIcon != 0) {
            ImageView icon = view.findViewById(R.id.itemIcon);
            icon.setImageResource(itemIcon);
        }
        return new ViewHolder(view);
    }

    @Override
    public void onBindViewHolder(@NonNull ViewHolder holder, int position) {
        ReviewRow row = rows.get(position);
        AppUi.showStatus(holder.status, row.status);
        if (holder.reference != null) holder.reference.setText("#" + row.id);
        holder.title.setText(row.title);
        holder.subtitle.setText(row.subtitle);
        holder.actionsLayout.removeAllViews();

        if (row.actions == null || row.actions.isEmpty()) {
            holder.actionsLayout.setVisibility(View.GONE);
            return;
        }

        holder.actionsLayout.setVisibility(View.VISIBLE);
        float density = holder.itemView.getResources().getDisplayMetrics().density;
        boolean stack = row.actions.size() > 2 ||
                holder.itemView.getResources().getConfiguration().screenWidthDp < 380 ||
                holder.itemView.getResources().getConfiguration().fontScale > 1.15f;
        holder.actionsLayout.setOrientation(stack ? LinearLayout.VERTICAL : LinearLayout.HORIZONTAL);

        for (ActionSpec spec : row.actions) {
            MaterialButton btn = new MaterialButton(holder.itemView.getContext());
            btn.setText(spec.label);
            btn.setAllCaps(false);
            btn.setTextSize(14);
            btn.setPaddingRelative(Math.round(10 * density), btn.getPaddingTop(),
                    Math.round(10 * density), btn.getPaddingBottom());
            if (spec.destructive) {
                btn.setTextColor(btn.getContext().getColor(R.color.danger));
                btn.setBackgroundTintList(ColorStateList.valueOf(btn.getContext().getColor(R.color.rose)));
            }
            LinearLayout.LayoutParams params = new LinearLayout.LayoutParams(
                    stack ? LinearLayout.LayoutParams.MATCH_PARENT : 0,
                    LinearLayout.LayoutParams.WRAP_CONTENT, stack ? 0 : 1);
            if (!stack && holder.actionsLayout.getChildCount() > 0) {
                params.setMarginStart(Math.round(8 * density));
            }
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
        final TextView reference;
        final TextView status;
        final TextView title;
        final TextView subtitle;
        final LinearLayout actionsLayout;

        ViewHolder(@NonNull View itemView) {
            super(itemView);
            reference = itemView.findViewById(R.id.itemReference);
            status = itemView.findViewById(R.id.itemStatus);
            title = itemView.findViewById(R.id.itemTitle);
            subtitle = itemView.findViewById(R.id.itemSubtitle);
            actionsLayout = itemView.findViewById(R.id.itemActions);
        }
    }
}
