package com.nhomxx.parttime;

import android.content.Context;
import android.content.res.ColorStateList;
import android.graphics.BitmapFactory;
import android.graphics.Typeface;
import android.text.InputType;
import android.view.Gravity;
import android.view.View;
import android.view.inputmethod.InputMethodManager;
import android.widget.ArrayAdapter;
import android.widget.CheckBox;
import android.widget.EditText;
import android.widget.ImageView;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.Spinner;
import android.widget.TextView;

import androidx.annotation.NonNull;
import com.google.android.material.button.MaterialButton;
import com.google.gson.JsonObject;
import java.text.NumberFormat;
import java.util.List;
import java.util.Locale;
import retrofit2.Call;
import retrofit2.Callback;
import retrofit2.Response;

/** A draft lives with the jobs tab. Only an explicit submit writes to the server. */
final class JobEditor {
    private static final int INFO = 0, SCHEDULE = 1, MAP = 2, REVIEW = 3;
    private static final String[] HEADINGS = {"Đăng tin", "Lịch làm", "Ghim địa điểm", "Xem lại tin"};
    private static final String[] NEXT = {"Tiếp: lịch làm", "Tiếp: địa điểm", "Xác nhận ghim", "Gửi duyệt"};

    private final EmployerJobsActivity host;
    private final List<Integer> categoryIds;
    private final List<String> categories;
    private final LinearLayout container, root, mapPanel, summary;
    private final View list;
    private final TextView heading, counter;
    private final MaterialButton next, photo;
    private final View[] steps;
    private final View[] track=new View[HEADINGS.length];
    private final Spinner category;
    private final EditText title, description, wage, count;
    private final CheckBox terms;
    private final ImageView preview;
    private final JobSchedule schedule;
    private JobLocation location;
    private int step;
    private byte[] cover;
    private boolean closed, sending;

    static void hideKeyboard(EmployerJobsActivity host) {
        View focus=host.getCurrentFocus();
        if (focus!=null) {
            ((InputMethodManager)host.getSystemService(Context.INPUT_METHOD_SERVICE))
                    .hideSoftInputFromWindow(focus.getWindowToken(),0);
            focus.clearFocus();
        }
    }

    static TextView label(Context context,String text,int size) {
        TextView view=new TextView(context);
        view.setTextSize(size);
        view.setText(text);
        view.setTextColor(context.getColor(size>=16 ? R.color.text_primary : R.color.muted));
        if (size>=16) view.setTypeface(Typeface.DEFAULT_BOLD);
        return view;
    }

    static MaterialButton button(Context context,String text,boolean primary) {
        MaterialButton button=new MaterialButton(context);
        button.setText(text);
        button.setAllCaps(false);
        button.setElevation(0);
        button.setTextSize(primary?16:14);
        button.setPaddingRelative(12,0,12,0);
        if (!primary) {
            button.setBackgroundTintList(ColorStateList.valueOf(android.graphics.Color.TRANSPARENT));
            button.setTextColor(context.getColor(R.color.forest));
        }
        return button;
    }

    private int dp(int value) { return Math.round(host.getResources().getDisplayMetrics().density*value); }
    private LinearLayout column() {
        LinearLayout view=new LinearLayout(host);
        view.setOrientation(LinearLayout.VERTICAL);
        return view;
    }
    private ScrollView scroller(View body) {
        ScrollView scroll=new ScrollView(host);
        scroll.addView(body,-1,-2);
        scroll.setVerticalScrollBarEnabled(false);
        return scroll;
    }

    JobEditor(EmployerJobsActivity host,List<Integer> ids,List<String> names) {
        this.host=host;
        categoryIds=ids;
        categories=names;
        list=host.findViewById(R.id.reviewPage);
        container=(LinearLayout)list.getParent();
        root=column();
        root.setPadding(dp(16),dp(8),dp(16),dp(6));
        LinearLayout bar=new LinearLayout(host);
        bar.setGravity(Gravity.CENTER_VERTICAL);
        MaterialButton back=button(host,"",false);
        back.setIconResource(R.drawable.ic_back);
        back.setIconGravity(MaterialButton.ICON_GRAVITY_TEXT_START);
        back.setIconPadding(0);
        back.setIconSize(dp(24));
        back.setIconTint(ColorStateList.valueOf(host.getColor(R.color.forest)));
        back.setContentDescription("Quay lại");
        back.setOnClickListener(v -> back());
        bar.addView(back,dp(44),dp(48));
        heading=label(host,"",20);
        bar.addView(heading,new LinearLayout.LayoutParams(0,-2,1));
        counter=label(host,"",14);
        counter.setTypeface(Typeface.DEFAULT_BOLD);
        counter.setTextColor(host.getColor(R.color.forest));
        bar.addView(counter);
        root.addView(bar,-1,-2);
        LinearLayout progress=new LinearLayout(host);
        for (int i=0;i<track.length;i++) {
            track[i]=new View(host);
            track[i].setBackgroundResource(R.drawable.soft_pill);
            LinearLayout.LayoutParams part=new LinearLayout.LayoutParams(0,dp(4),1);
            part.setMargins(i==0?0:dp(3),0,i==track.length-1?0:dp(3),dp(10));
            progress.addView(track[i],part);
        }
        root.addView(progress,-1,-2);

        LinearLayout fields=column();
        LinearLayout sheet=column();
        fields.setBackgroundResource(R.drawable.surface_card);
        fields.setPadding(dp(14),dp(4),dp(14),dp(16));
        sheet.addView(fields,-1,-2);
        title=AppUi.addField(fields,"Tên công việc");
        title.setInputType(InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_FLAG_CAP_SENTENCES
                | InputType.TYPE_TEXT_FLAG_MULTI_LINE);
        title.setHorizontallyScrolling(false);
        TextView group=label(host,"Nhóm việc",13);
        group.setPadding(dp(3),dp(14),0,dp(4));
        fields.addView(group);
        category=new Spinner(host);
        category.setAdapter(new ArrayAdapter<>(host,R.layout.wrapping_option,names));
        category.setMinimumHeight(dp(52));
        category.setBackgroundResource(R.drawable.surface_card);
        category.setContentDescription("Nhóm việc");
        android.widget.FrameLayout dropdown=new android.widget.FrameLayout(host);
        dropdown.addView(category,-1,-2);
        ImageView chevron=new ImageView(host);
        chevron.setImageResource(R.drawable.ic_go);
        chevron.setRotation(90f);
        chevron.setColorFilter(host.getColor(R.color.forest));
        android.widget.FrameLayout.LayoutParams icon=new android.widget.FrameLayout.LayoutParams(dp(22),dp(22),Gravity.END|Gravity.CENTER_VERTICAL);
        icon.setMarginEnd(dp(12));
        dropdown.addView(chevron,icon);
        fields.addView(dropdown,-1,-2);
        LinearLayout pay=new LinearLayout(host);
        LinearLayout left=column(),right=column();
        left.setPadding(0,0,dp(5),0);
        right.setPadding(dp(5),0,0,0);
        if (host.getResources().getConfiguration().screenWidthDp < 380
                || host.getResources().getConfiguration().fontScale > 1.1f) {
            pay.setOrientation(LinearLayout.VERTICAL);
            left.setPadding(0,0,0,0);
            right.setPadding(0,0,0,0);
            pay.addView(left,-1,-2);
            pay.addView(right,-1,-2);
        } else {
            pay.addView(left,new LinearLayout.LayoutParams(0,-2,3));
            pay.addView(right,new LinearLayout.LayoutParams(0,-2,2));
        }
        wage=AppUi.addField(left,"Lương đ/giờ");
        count=AppUi.addField(right,"Số người");
        for (EditText field : new EditText[]{wage,count}) {
            field.setInputType(InputType.TYPE_CLASS_NUMBER);
            field.setSingleLine();
        }
        fields.addView(pay,-1,-2);
        description=AppUi.addField(fields,"Mô tả công việc");
        description.setInputType(InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_FLAG_MULTI_LINE | InputType.TYPE_TEXT_FLAG_CAP_SENTENCES);
        description.setMinLines(3);
        description.setGravity(Gravity.TOP);
        preview=new ImageView(host);
        preview.setScaleType(ImageView.ScaleType.CENTER_CROP);
        preview.setVisibility(View.GONE);
        LinearLayout.LayoutParams coverParams=new LinearLayout.LayoutParams(-1,dp(146));
        coverParams.topMargin=dp(12);
        sheet.addView(preview,coverParams);
        photo=button(host,"＋  Thêm ảnh · Chỉ trên máy này",false);
        photo.setOnClickListener(v -> choosePhoto());
        photo.setBackgroundTintList(ColorStateList.valueOf(host.getColor(R.color.sage)));
        LinearLayout.LayoutParams photoParams=new LinearLayout.LayoutParams(-1,-2);
        photoParams.topMargin=dp(10);
        sheet.addView(photo,photoParams);
        LinearLayout shiftPanel=column();
        schedule=new JobSchedule(host,shiftPanel,() -> number(count));
        mapPanel=column();
        LinearLayout review=column();
        summary=column();
        summary.setBackgroundResource(R.drawable.surface_card);
        summary.setPadding(dp(16),dp(16),dp(16),dp(16));
        review.addView(summary,-1,-2);
        MaterialButton rules=button(host,"Điều khoản đăng tin ↗",false);
        rules.setOnClickListener(v -> host.session.openPage(host,"/terms"));
        review.addView(rules,-1,-2);
        terms=new CheckBox(host);
        terms.setText("Tôi đồng ý điều khoản, công khai lương, không thu phí hay đặt cọc và không giữ giấy tờ.");
        review.addView(terms,-1,-2);
        steps=new View[]{scroller(sheet),scroller(shiftPanel),mapPanel,scroller(review)};
        for (View view:steps) root.addView(view,new LinearLayout.LayoutParams(-1,0,1));
        next=button(host,"",true);
        next.setOnClickListener(v -> advance());
        root.addView(next,-1,-2);
        list.setVisibility(View.GONE);
        container.addView(root,0,new LinearLayout.LayoutParams(-1,0,1));
        show(INFO);
    }

    private void choosePhoto() {
        if (cover!=null) {
            cover=null;
            preview.setImageDrawable(null);
            preview.setVisibility(View.GONE);
            photo.setText("＋  Thêm ảnh · Chỉ trên máy này");
            return;
        }
        photo.setEnabled(false);
        next.setEnabled(false);
        host.photos.pick(1024,(bytes,error) -> {
            if (closed) return;
            photo.setEnabled(true);
            next.setEnabled(true);
            if (error) host.photos.error();
            if (bytes==null) return;
            cover=bytes;
            preview.setImageBitmap(BitmapFactory.decodeByteArray(bytes,0,bytes.length));
            preview.setVisibility(View.VISIBLE);
            photo.setText("Bỏ ảnh");
        });
    }

    private void show(int position) {
        hideKeyboard(host);
        if (step==MAP && location!=null) location.pause();
        step=position;
        for(int i=0;i<track.length;i++) {
            track[i].setBackgroundTintList(ColorStateList.valueOf(host.getColor(
                    i<=step?R.color.forest:R.color.card_border)));
        }
        heading.setText(HEADINGS[step]);
        counter.setText((step+1)+" / "+HEADINGS.length);
        next.setText(NEXT[step]);
        for (int i=0;i<steps.length;i++) steps[i].setVisibility(i==step?View.VISIBLE:View.GONE);
        steps[step].setAlpha(.55f);
        steps[step].animate().alpha(1f).setDuration(140).start();
        if (step==MAP) {
            if (location==null) location=new JobLocation(host,mapPanel);
            location.enter();
        }
        if (step==REVIEW) {
            summary.removeAllViews();
            terms.setChecked(false);
            TextView badge=label(host,categories.get(category.getSelectedItemPosition()),13);
            badge.setBackgroundResource(R.drawable.soft_pill);
            badge.setTextColor(host.getColor(R.color.forest));
            badge.setPadding(dp(10),dp(5),dp(10),dp(5));
            summary.addView(badge,-2,-2);
            line(text(title),20);
            line(NumberFormat.getIntegerInstance(new Locale("vi","VN")).format(number(wage))
                    +" đ/giờ  ·  "+number(count)+" người",16).setTextColor(host.getColor(R.color.forest));
            LinearLayout shiftSummary=column();
            shiftSummary.setBackgroundResource(R.drawable.schedule_panel);
            shiftSummary.setPadding(dp(12),dp(12),dp(12),dp(12));
            LinearLayout.LayoutParams shiftParams=new LinearLayout.LayoutParams(-1,-2);
            shiftParams.setMargins(0,dp(12),0,dp(4));
            summary.addView(shiftSummary,shiftParams);
            SchedulePanel.show(shiftSummary,"Lịch làm",schedule.toJson());
            TextView site=line(location.text(),15);
            android.graphics.drawable.Drawable pin=host.getDrawable(R.drawable.job_pin);
            pin.setBounds(0,0,dp(20),dp(25));
            site.setCompoundDrawables(pin,null,null,null);
            site.setCompoundDrawablePadding(dp(8));
            MaterialButton link=button(host,"Xem trên Google Maps ↗",false);
            link.setOnClickListener(v -> location.openMaps());
            summary.addView(link,-1,-2);
            if (cover!=null) {
                ImageView image=new ImageView(host);
                image.setScaleType(ImageView.ScaleType.CENTER_CROP);
                image.setImageDrawable(preview.getDrawable());
                summary.addView(image,-1,dp(120));
            }
            line(text(description),15);
            steps[step].scrollTo(0,0);
        }
    }

    private TextView line(String value,int size) {
        TextView item=label(host,value,size);
        item.setPadding(0,dp(8),0,0);
        summary.addView(item);
        return item;
    }

    void permissionResult() { if (!closed && step==MAP) location.locate(false); }
    void back() {
        if (sending) return;
        if (step>0) show(step-1);
        else leave(() -> host.closeForm(false));
    }
    void leave(Runnable action) {
        if (sending) { host.showToast("Đang gửi tin…"); return; }
        if (cover==null && text(title).isEmpty() && text(description).isEmpty() && text(wage).isEmpty()
                && text(count).isEmpty() && schedule.isEmpty()) {action.run();return;}
        Sheet.confirm(host,"Bỏ bản nháp?","Nội dung vừa nhập sẽ mất.","Bỏ tin",true,action);
    }
    void close() {
        closed=true;
        if (location!=null) location.close();
        container.removeView(root);
        list.setVisibility(View.VISIBLE);
    }

    private String text(EditText field) {return field.getText().toString().trim();}
    private int number(EditText field) {
        try {return Integer.parseInt(text(field));} catch (NumberFormatException invalid) {return 0;}
    }
    private void invalid(EditText field,String error) {
        field.setError(error);
        field.requestFocus();
    }

    private void advance() {
        if (sending) return;
        if (step==INFO) {
            if (text(title).isEmpty()) invalid(title,"Nhập tên công việc");
            else if (number(wage)<=0) invalid(wage,"Nhập số tiền dương");
            else if (number(count)<=0) invalid(count,"Ít nhất 1 người");
            else if (text(description).isEmpty()) invalid(description,"Nhập mô tả");
            else show(SCHEDULE);
            return;
        }
        if (step==SCHEDULE) {
            if (schedule.isEmpty()) host.showToast("Thêm ít nhất một ca làm");
            else show(MAP);
            return;
        }
        if (step==MAP) {
            if (location.validate()) show(REVIEW);
            return;
        }
        if (!terms.isChecked()) {host.showToast("Cần đồng ý điều khoản trước khi đăng");return;}
        JsonObject body=new JsonObject();
        body.addProperty("categoryId",categoryIds.get(category.getSelectedItemPosition()));
        body.addProperty("title",text(title));
        body.addProperty("description",text(description));
        body.addProperty("location",location.text());
        body.addProperty("latitude",location.pin().getLatitude());
        body.addProperty("longitude",location.pin().getLongitude());
        body.addProperty("hourlyWage",number(wage));
        body.addProperty("headcount",number(count));
        body.add("shifts",schedule.toJson());
        body.addProperty("acceptTerms",true);
        sending=true;
        next.setEnabled(false);
        next.setText("Đang gửi…");
        host.session.api.createJob(body).enqueue(new Callback<>() {
            @Override public void onResponse(@NonNull Call<JsonObject> call,@NonNull Response<JsonObject> response) {
                if (closed || response.code()==401) return;
                if (!response.isSuccessful()) { retry(ApiClient.extractError(response)); return; }
                int id=response.body()==null?0:ReviewActivity.numInt(response.body(),"id");
                if (cover!=null && id>0) {
                    host.photos.save(host.coverKey(id),cover,(bytes,error)->done(error));
                } else done(cover!=null);
            }
            @Override public void onFailure(@NonNull Call<JsonObject> call,@NonNull Throwable failure) {
                if (!closed) retry("Không thể xác nhận. Kiểm tra tin đã đăng trước khi gửi lại.");
            }
        });
    }
    private void retry(String message) {
        sending=false;
        next.setEnabled(true);
        next.setText(NEXT[REVIEW]);
        host.showToast(message);
    }
    private void done(boolean failedPhoto) {
        if (closed) return;
        host.showToast(failedPhoto?"Đã gửi tin, chưa lưu được ảnh":"Đã gửi tin chờ duyệt");
        host.closeForm(true);
    }
}
