package com.nhomxx.parttime;

import android.content.res.ColorStateList;
import android.os.Bundle;
import android.view.View;
import android.widget.Button;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.ProgressBar;
import android.widget.TextView;
import android.widget.Toast;

import androidx.appcompat.app.AlertDialog;
import androidx.appcompat.app.AppCompatActivity;
import androidx.recyclerview.widget.LinearLayoutManager;
import androidx.recyclerview.widget.RecyclerView;

import com.google.android.material.button.MaterialButton;
import com.google.android.material.dialog.MaterialAlertDialogBuilder;
import com.google.gson.JsonObject;

import java.util.List;
import java.util.function.Consumer;

import retrofit2.Call;

public abstract class ReviewActivity extends AppCompatActivity {
    protected TextView titleView;
    protected LinearLayout filterContainer;
    protected ProgressBar progressBar;
    protected TextView errorView;
    protected Button retryButton;
    protected TextView emptyText;
    protected RecyclerView recyclerView;
    protected ReviewAdapter adapter;
    protected Session session;
    private Call<?> activeCall;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        session = new Session(this);
        if (!session.isLoggedIn()) {
            ApiClient.handleUnauthorized(this);
            return;
        }
        AppUi.showScreen(this, R.layout.activity_review_list);

        titleView = findViewById(R.id.reviewTitle);
        filterContainer = findViewById(R.id.reviewFilterContainer);
        progressBar = findViewById(R.id.reviewProgress);
        errorView = findViewById(R.id.reviewError);
        retryButton = findViewById(R.id.reviewRetryButton);
        emptyText = findViewById(R.id.reviewEmptyText);
        recyclerView = findViewById(R.id.reviewList);

        View backButton = findViewById(R.id.reviewBackButton);
        if (backButton != null) {
            backButton.setOnClickListener(v -> finish());
        }
        View refreshButton = findViewById(R.id.reviewRefreshButton);
        if (refreshButton != null) {
            refreshButton.setOnClickListener(v -> loadItems());
        }

        adapter = new ReviewAdapter(itemIcon());
        recyclerView.setLayoutManager(new LinearLayoutManager(this));
        recyclerView.setAdapter(adapter);

        retryButton.setOnClickListener(v -> loadItems());
    }

    @Override
    protected void onDestroy() {
        if (activeCall != null) {
            activeCall.cancel();
        }
        super.onDestroy();
    }

    protected void trackCall(Call<?> call) {
        if (activeCall != null) {
            activeCall.cancel();
        }
        activeCall = call;
    }

    protected abstract void loadItems();

    // Employer lists provide an icon. Moderation lists show the record number.
    protected int itemIcon() {
        return 0;
    }

    protected void showLoading() {
        recyclerView.setVisibility(View.GONE);
        progressBar.setVisibility(View.VISIBLE);
        errorView.setVisibility(View.GONE);
        retryButton.setVisibility(View.GONE);
        emptyText.setVisibility(View.GONE);
    }

    protected void showError(String message) {
        progressBar.setVisibility(View.GONE);
        errorView.setVisibility(View.VISIBLE);
        errorView.setText(message);
        retryButton.setVisibility(View.VISIBLE);
        emptyText.setVisibility(View.GONE);
    }

    protected void showRows(List<ReviewAdapter.ReviewRow> rows) {
        progressBar.setVisibility(View.GONE);
        errorView.setVisibility(View.GONE);
        retryButton.setVisibility(View.GONE);
        adapter.setRows(rows);
        recyclerView.setVisibility(rows.isEmpty() ? View.GONE : View.VISIBLE);
        recyclerView.scrollToPosition(0);
        emptyText.setVisibility(rows.isEmpty() ? View.VISIBLE : View.GONE);
    }

    protected MaterialButton addFilterChip(String label, boolean active, View.OnClickListener onClick) {
        MaterialButton button = new MaterialButton(this);
        button.setText(label);
        button.setAllCaps(false);
        button.setTextSize(14);
        button.setElevation(0);
        float density = getResources().getDisplayMetrics().density;
        button.setCornerRadius(Math.round((session.isEmployer() ? 26 : 9) * density));
        LinearLayout.LayoutParams params = new LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT,
                LinearLayout.LayoutParams.WRAP_CONTENT);
        params.setMarginEnd(Math.round(8 * density));
        button.setLayoutParams(params);
        styleFilterButton(button, active);
        button.setOnClickListener(onClick);
        filterContainer.addView(button);
        return button;
    }

    protected void styleFilterButton(MaterialButton button, boolean active) {
        button.setSelected(active);
        int primary = session.isEmployer() ? R.color.forest : R.color.brand;
        int onPrimary = session.isEmployer() ? R.color.on_forest : R.color.on_brand;
        button.setBackgroundTintList(ColorStateList.valueOf(getColor(active ? primary : R.color.surface)));
        button.setTextColor(getColor(active ? onPrimary : R.color.muted));
        button.setStrokeColor(ColorStateList.valueOf(getColor(active ? primary : R.color.card_border)));
        button.setStrokeWidth(Math.round(getResources().getDisplayMetrics().density));
    }

    protected void showConfirmDialog(String title, String message, String confirmLabel, Runnable onConfirm) {
        new MaterialAlertDialogBuilder(this)
                .setTitle(title)
                .setMessage(message)
                .setNegativeButton("Hủy", null)
                .setPositiveButton(confirmLabel, (dialog, which) -> onConfirm.run())
                .show();
    }

    protected void showReasonDialog(String title, String hint, String confirmLabel, Consumer<String> onSubmit) {
        int pad = Math.round(16 * getResources().getDisplayMetrics().density);
        LinearLayout box = new LinearLayout(this);
        box.setPadding(pad, pad / 2, pad, 0);
        EditText input = AppUi.addField(box, hint);

        AlertDialog dialog = new MaterialAlertDialogBuilder(this)
                .setTitle(title)
                .setView(box)
                .setNegativeButton("Hủy", null)
                .setPositiveButton(confirmLabel, null)
                .create();

        dialog.setOnShowListener(d -> dialog.getButton(AlertDialog.BUTTON_POSITIVE).setOnClickListener(v -> {
            String reason = input.getText().toString().trim();
            if (reason.isEmpty()) {
                input.setError("Vui lòng nhập lý do/kết luận");
                return;
            }
            dialog.dismiss();
            onSubmit.accept(reason);
        }));
        dialog.show();
    }

    protected void showToast(String message) {
        Toast.makeText(this, message, Toast.LENGTH_SHORT).show();
    }

    protected static String str(JsonObject obj, String key) {
        return obj.has(key) && !obj.get(key).isJsonNull() ? obj.get(key).getAsString() : "";
    }

    protected static int numInt(JsonObject obj, String key) {
        if (obj.has(key) && !obj.get(key).isJsonNull()) {
            try {
                return obj.get(key).getAsInt();
            } catch (Exception ignored) {
            }
        }
        return 0;
    }

    protected static String formatVnd(long amount) {
        return String.format("%,d đ", amount).replace(',', '.');
    }
}
