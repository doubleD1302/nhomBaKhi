package com.nhomxx.parttime;

import android.os.Bundle;
import android.view.LayoutInflater;
import android.view.View;
import android.view.ViewGroup;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.TextView;

import androidx.annotation.NonNull;
import androidx.recyclerview.widget.RecyclerView;

import com.google.gson.JsonElement;
import com.google.gson.JsonObject;

import java.util.ArrayList;
import java.util.List;
import java.util.Locale;

/** Hỏi đáp của một tin: nhà tuyển dụng trả lời, quản trị viên theo dõi. */
public class CommentsActivity extends ReviewActivity {
    static final String JOB_ID = "jobId";

    private final List<JsonObject> comments = new ArrayList<>();
    private final CommentAdapter commentAdapter = new CommentAdapter();
    private int jobId;
    private EditText input;
    private TextView replyLabel;
    private JsonObject replyTo;

    @Override protected boolean canOpen(Session session) { return session.isAdmin() || session.isEmployer(); }

    @Override protected void onReady(Bundle state) {
        super.onReady(state);
        jobId = getIntent().getIntExtra(JOB_ID, 0);
        titleView.setText("Hỏi đáp");
        recyclerView.setAdapter(commentAdapter);
        emptyText.setText("Chưa có câu hỏi nào");
        LinearLayout page = findViewById(R.id.reviewPage);
        // Khung trống đẩy ô nhập xuống đáy khi danh sách đang ẩn.
        getLayoutInflater().inflate(R.layout.comment_input, page, true);
        input = findViewById(R.id.commentInput);
        replyLabel = findViewById(R.id.commentReplyLabel);
        replyLabel.setOnClickListener(v -> setReplyTo(null));
        findViewById(R.id.commentSend).setOnClickListener(v -> submit());
        loadItems();
    }

    @Override protected void loadItems() {
        load(session.api.getComments(jobId), data -> {
            titleView.setText(str(data, "title"));
            comments.clear();
            for (JsonElement item : data.getAsJsonArray("comments")) comments.add(item.getAsJsonObject());
            commentAdapter.notifyDataSetChanged();
            showList(comments.isEmpty());
        });
    }

    private void setReplyTo(JsonObject comment) {
        replyTo = comment;
        replyLabel.setVisibility(comment == null ? View.GONE : View.VISIBLE);
        if (comment != null) {
            replyLabel.setText("Trả lời " + str(comment, "author") + "   ✕");
            input.requestFocus();
        }
    }

    private void submit() {
        String content = input.getText().toString().trim();
        if (content.isEmpty()) return;
        JsonObject body = new JsonObject();
        body.addProperty("content", content);
        if (replyTo != null) body.addProperty("parentId", numInt(replyTo, "id"));
        send(session.api.addComment(jobId, body), done -> {
            input.setText("");
            setReplyTo(null);
            loadItems();
        });
    }

    private void flag(JsonObject comment) {
        Sheet.reason(this, "Vì sao gắn cờ bình luận?", FLAG_COMMENT_REASONS, "Gắn cờ", reason -> {
            JsonObject body = new JsonObject();
            body.addProperty("reason", reason);
            send(session.api.flagComment(numInt(comment, "id"), body),
                    done -> showToast("Đã gửi quản trị viên kiểm tra"));
        });
    }

    private void delete(JsonObject comment) {
        Sheet.confirm(this, "Xóa bình luận?", str(comment, "content"), "Xóa", true,
                () -> send(session.api.deleteComment(numInt(comment, "id")), done -> loadItems()));
    }

    private final class CommentAdapter extends RecyclerView.Adapter<RecyclerView.ViewHolder> {
        @NonNull @Override public RecyclerView.ViewHolder onCreateViewHolder(@NonNull ViewGroup parent, int type) {
            View view = LayoutInflater.from(parent.getContext()).inflate(R.layout.item_comment, parent, false);
            return new RecyclerView.ViewHolder(view) { };
        }

        @Override public void onBindViewHolder(@NonNull RecyclerView.ViewHolder holder, int position) {
            JsonObject comment = comments.get(position);
            View row = holder.itemView;
            boolean mine = comment.get("mine").getAsBoolean();
            boolean isReply = comment.has("parentId") && !comment.get("parentId").isJsonNull();
            String author = str(comment, "author");

            ViewGroup.MarginLayoutParams params = (ViewGroup.MarginLayoutParams) row.getLayoutParams();
            params.setMarginStart(isReply ? Math.round(32 * getResources().getDisplayMetrics().density) : 0);
            row.setLayoutParams(params);
            ((TextView) row.findViewById(R.id.commentAvatar)).setText(initial(author));
            ((TextView) row.findViewById(R.id.commentAuthor)).setText(mine ? "Bạn" : author);
            row.findViewById(R.id.commentOwner).setVisibility(
                    comment.get("fromEmployer").getAsBoolean() ? View.VISIBLE : View.GONE);
            ((TextView) row.findViewById(R.id.commentText)).setText(str(comment, "content"));
            ((TextView) row.findViewById(R.id.commentTime)).setText(AppUi.timeAgo(str(comment, "createdAt")));
            row.findViewById(R.id.commentReply).setOnClickListener(v -> setReplyTo(comment));
            row.findViewById(R.id.commentMore).setOnClickListener(v -> {
                Sheet menu = new Sheet(CommentsActivity.this, "Bình luận của " + (mine ? "bạn" : author));
                if (mine) menu.option(R.drawable.ic_trash, "Xóa", true, () -> delete(comment));
                else menu.option(R.drawable.ic_flag, "Gắn cờ", false, () -> flag(comment));
                menu.show();
            });
        }

        @Override public int getItemCount() { return comments.size(); }

        private String initial(String name) {
            String[] words = name.trim().split("\\s+");
            String last = words[words.length - 1];
            return last.isEmpty() ? "?" : last.substring(0, 1).toUpperCase(Locale.ROOT);
        }
    }
}
