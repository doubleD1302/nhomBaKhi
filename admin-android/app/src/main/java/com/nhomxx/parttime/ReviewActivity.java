package com.nhomxx.parttime;

import android.os.Bundle;
import android.view.View;
import android.widget.Button;
import android.widget.TextView;

import androidx.recyclerview.widget.LinearLayoutManager;
import androidx.recyclerview.widget.RecyclerView;

import androidx.swiperefreshlayout.widget.SwipeRefreshLayout;

import com.google.android.material.button.MaterialButton;

import java.util.List;
import java.util.function.Consumer;

import androidx.annotation.NonNull;
import retrofit2.Call;
import retrofit2.Callback;
import retrofit2.Response;

public abstract class ReviewActivity extends ManagementActivity {
    protected TextView titleView;
    /** Nút ở góc phải thanh tiêu đề, mặc định ẩn. Xem setHeaderAction. */
    protected MaterialButton headerAction;
    private TextView filterChip;
    protected View progressBar;
    protected TextView errorView;
    protected Button retryButton;
    protected TextView emptyText;
    protected RecyclerView recyclerView;
    protected ReviewAdapter adapter;
    private Call<?> activeCall;

    @Override
    protected void onReady(Bundle savedInstanceState) {
        AppUi.showScreen(this, R.layout.activity_review_list);

        titleView = findViewById(R.id.reviewTitle);
        headerAction = findViewById(R.id.reviewHeaderAction);
        filterChip = findViewById(R.id.reviewFilter);
        progressBar = findViewById(R.id.reviewProgress);
        errorView = findViewById(R.id.reviewError);
        retryButton = findViewById(R.id.reviewRetryButton);
        emptyText = findViewById(R.id.reviewEmptyText);
        recyclerView = findViewById(R.id.reviewList);

        View backButton = findViewById(R.id.reviewBackButton);
        backButton.setOnClickListener(v -> getOnBackPressedDispatcher().onBackPressed());
        // Màn hình nằm trên thanh dưới thì không cần nút quay lại.
        backButton.setVisibility(TaskBar.isTab(this) ? View.GONE : View.VISIBLE);
        SwipeRefreshLayout swipe = findViewById(R.id.reviewSwipe);
        swipe.setColorSchemeColors(com.google.android.material.color.MaterialColors.getColor(
                swipe, androidx.appcompat.R.attr.colorPrimary));
        swipe.setOnRefreshListener(() -> {
            swipe.setRefreshing(false);
            loadItems();
        });

        adapter = new ReviewAdapter(this);
        recyclerView.setLayoutManager(new LinearLayoutManager(this));
        recyclerView.setAdapter(adapter);
        recyclerView.setItemAnimator(null);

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

    protected void showRows(List<ReviewAdapter.Row> rows) {
        adapter.setRows(rows);
        recyclerView.scrollToPosition(0);
        showList(rows.isEmpty());
    }

    /** Hiện danh sách hoặc dòng "chưa có dữ liệu". */
    protected void showList(boolean empty) {
        progressBar.setVisibility(View.GONE);
        errorView.setVisibility(View.GONE);
        retryButton.setVisibility(View.GONE);
        recyclerView.setVisibility(empty ? View.GONE : View.VISIBLE);
        emptyText.setVisibility(empty ? View.VISIBLE : View.GONE);
    }

    /** Tải dữ liệu cho cả màn hình: có khung chờ, lỗi thì hiện nút thử lại. */
    protected <T> void load(Call<T> call, Consumer<T> onLoaded) {
        showLoading();
        trackCall(call);
        call.enqueue(new Callback<>() {
            @Override public void onResponse(@NonNull Call<T> call, @NonNull Response<T> response) {
                if (call.isCanceled() || isDestroyed() || response.code() == 401) return;
                if (response.isSuccessful() && response.body() != null) onLoaded.accept(response.body());
                else showError(ApiClient.extractError(response));
            }
            @Override public void onFailure(@NonNull Call<T> call, @NonNull Throwable error) {
                if (!call.isCanceled() && !isDestroyed()) showError("Không thể kết nối máy chủ.");
            }
        });
    }

    /**
     * Bộ lọc gọn: một nút hiện mục đang chọn, bấm vào thì mở danh sách.
     * options gồm các cặp {mã, tên}.
     */
    protected void setFilter(String title, String[][] options, String current, Consumer<String> onPick) {
        filterChip.setVisibility(View.VISIBLE);
        for (String[] option : options) if (option[0].equals(current)) filterChip.setText(option[1]);
        filterChip.setOnClickListener(v -> {
            Sheet sheet = new Sheet(this, title);
            for (String[] option : options) {
                sheet.choice(option[1], option[0].equals(current), () -> {
                    setFilter(title, options, option[0], onPick);
                    onPick.accept(option[0]);
                });
            }
            sheet.show();
        });
    }

    protected void setHeaderAction(int icon, String label, Runnable run) {
        headerAction.setVisibility(View.VISIBLE);
        headerAction.setIconResource(icon);
        headerAction.setText(label);
        headerAction.setOnClickListener(v -> run.run());
    }

    protected void showConfirmDialog(String title, String message, String confirmLabel, Runnable onConfirm) {
        Sheet.confirm(this, title, message, confirmLabel, false, onConfirm);
    }

    static final String[] FLAG_COMMENT_REASONS = {"Đòi tiền hoặc đặt cọc", "Quấy rối, xúc phạm",
            "Lộ thông tin cá nhân", "Spam hoặc quảng cáo", "Thông tin sai sự thật"};
}
