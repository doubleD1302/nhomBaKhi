package com.nhomxx.parttime;

import android.view.LayoutInflater;
import android.view.View;
import android.view.ViewGroup;
import android.widget.Button;
import android.widget.TextView;

import androidx.annotation.NonNull;
import androidx.recyclerview.widget.RecyclerView;

import java.util.ArrayList;
import java.util.List;
import java.util.function.IntConsumer;

public class PayrollAdapter extends RecyclerView.Adapter<PayrollAdapter.ViewHolder> {

    public static class PayrollRow {
        public final int id;
        public final String title;
        public final String details;
        public final String amount;
        public final String status;

        public PayrollRow(int id, String title, String details, String amount, String status) {
            this.id = id;
            this.title = title;
            this.details = details;
            this.amount = amount;
            this.status = status;
        }
    }

    private final List<PayrollRow> rows = new ArrayList<>();
    private final IntConsumer onApproveClick;

    public PayrollAdapter(IntConsumer onApproveClick) {
        this.onApproveClick = onApproveClick;
    }

    public void setRows(List<PayrollRow> nextRows) {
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
                .inflate(R.layout.item_payroll, parent, false);
        return new ViewHolder(view);
    }

    @Override
    public void onBindViewHolder(@NonNull ViewHolder holder, int position) {
        PayrollRow row = rows.get(position);
        AppUi.showStatus(holder.status, row.status);
        holder.amount.setText(row.amount);
        holder.title.setText(row.title);
        holder.details.setText(row.details);
        holder.approveButton.setVisibility("CHO_DUYET".equals(row.status) ? View.VISIBLE : View.GONE);
        holder.approveButton.setOnClickListener(v -> onApproveClick.accept(row.id));
    }

    @Override
    public int getItemCount() {
        return rows.size();
    }

    static class ViewHolder extends RecyclerView.ViewHolder {
        final TextView title;
        final TextView status;
        final TextView amount;
        final TextView details;
        final Button approveButton;

        ViewHolder(@NonNull View itemView) {
            super(itemView);
            status = itemView.findViewById(R.id.payrollItemStatus);
            amount = itemView.findViewById(R.id.payrollAmount);
            title = itemView.findViewById(R.id.payrollItemTitle);
            details = itemView.findViewById(R.id.payrollItemDetails);
            approveButton = itemView.findViewById(R.id.approvePayrollButton);
        }
    }
}
