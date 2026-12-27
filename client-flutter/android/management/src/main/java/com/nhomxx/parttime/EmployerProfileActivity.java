package com.nhomxx.parttime;

import android.os.Bundle;
import androidx.activity.OnBackPressedCallback;
import com.google.android.material.dialog.MaterialAlertDialogBuilder;
import java.util.Arrays;
import android.util.Log;
import android.view.View;
import android.widget.Button;
import android.widget.ProgressBar;
import android.widget.TextView;
import android.widget.Toast;

import androidx.annotation.NonNull;

import com.google.android.material.textfield.TextInputEditText;
import com.google.gson.JsonObject;

import retrofit2.Call;
import retrofit2.Callback;
import retrofit2.Response;

public class EmployerProfileActivity extends ManagementActivity {
    private static final String TAG = "NHOMXX_EmployerProfile";
    private static final String STATE_LOADED = "state_loaded";
    private static final String STATE_COMPANY = "state_company";
    private static final String STATE_TAX = "state_tax";
    private static final String STATE_ADDR = "state_addr";
    private static final String STATE_LICENSE = "state_license";
    private static final String STATE_CONTACT = "state_contact";
    private static final String STATE_PHONE = "state_phone";
    private static final String STATE_BANNER = "state_banner";

    private TextView statusBanner;
    private TextInputEditText companyNameInput;
    private TextInputEditText taxCodeInput;
    private TextInputEditText addressInput;
    private TextInputEditText licenseUrlInput;
    private TextInputEditText contactNameInput;
    private TextInputEditText phoneInput;
    private ProgressBar progressBar;
    private TextView errorView;
    private Button saveButton;
    private Call<JsonObject> activeCall;
    private boolean restoredFromState = false;
    private String[] savedFields;

    private String[] fields() {
        return new String[]{textOf(companyNameInput), textOf(taxCodeInput), textOf(addressInput),
                textOf(licenseUrlInput), textOf(contactNameInput), textOf(phoneInput)};
    }

    void beforeLeaving(Runnable navigate) {
        if (!saveButton.isEnabled()) return;
        if (Arrays.equals(savedFields, fields())) {
            navigate.run();
            return;
        }
        new MaterialAlertDialogBuilder(this)
                .setTitle("Bỏ thay đổi chưa lưu?")
                .setMessage("Thông tin công ty vừa chỉnh sửa sẽ bị mất nếu bạn rời trang.")
                .setNegativeButton("Ở lại", null)
                .setPositiveButton("Rời trang", (dialog, which) -> navigate.run())
                .show();
    }

    @Override
    protected boolean canOpen(Session session) {
        return session.isEmployer();
    }

    @Override
    protected void onReady(Bundle savedInstanceState) {
        AppUi.showScreen(this, R.layout.activity_employer_profile);

        android.widget.ImageView logo = findViewById(R.id.companyLogo);
        Runnable render = () -> photos.bind(logo,logoKey(),R.drawable.storefront);
        render.run();
        View.OnClickListener choose = v -> photos.edit(logoKey(),"Logo doanh nghiệp",512,render);
        logo.setOnClickListener(choose);
        findViewById(R.id.editLogo).setOnClickListener(choose);
        findViewById(R.id.privacyButton).setOnClickListener(v -> session.openPage(this, "/privacy"));
        findViewById(R.id.deleteAccountButton).setOnClickListener(v -> session.openPage(this, "/delete-account"));
        statusBanner = findViewById(R.id.employerStatusBanner);
        companyNameInput = findViewById(R.id.companyNameInput);
        taxCodeInput = findViewById(R.id.taxCodeInput);
        addressInput = findViewById(R.id.addressInput);
        licenseUrlInput = findViewById(R.id.licenseUrlInput);
        contactNameInput = findViewById(R.id.contactNameInput);
        phoneInput = findViewById(R.id.phoneInput);
        progressBar = findViewById(R.id.saveProfileProgress);
        errorView = findViewById(R.id.saveProfileError);
        saveButton = findViewById(R.id.saveProfileButton);
        savedFields = fields();
        findViewById(R.id.employerProfileBackButton).setOnClickListener(v -> beforeLeaving(this::finish));
        getOnBackPressedDispatcher().addCallback(this, new OnBackPressedCallback(true) {
            @Override public void handleOnBackPressed() {
                beforeLeaving(EmployerProfileActivity.this::finish);
            }
        });

        saveButton.setOnClickListener(v -> saveProfile());

        if (savedInstanceState != null && savedInstanceState.getBoolean(STATE_LOADED, false)) {
            restoredFromState = true;
            savedFields = savedInstanceState.getStringArray("saved_fields");
            statusBanner.setText(savedInstanceState.getString(STATE_BANNER, ""));
            companyNameInput.setText(savedInstanceState.getString(STATE_COMPANY, ""));
            taxCodeInput.setText(savedInstanceState.getString(STATE_TAX, ""));
            addressInput.setText(savedInstanceState.getString(STATE_ADDR, ""));
            licenseUrlInput.setText(savedInstanceState.getString(STATE_LICENSE, ""));
            contactNameInput.setText(savedInstanceState.getString(STATE_CONTACT, ""));
            phoneInput.setText(savedInstanceState.getString(STATE_PHONE, ""));
        } else {
            loadProfile();
        }
    }

    @Override
    protected void onSaveInstanceState(@NonNull Bundle outState) {
        super.onSaveInstanceState(outState);
        outState.putBoolean(STATE_LOADED, true);
        outState.putStringArray("saved_fields", savedFields);
        outState.putString(STATE_BANNER, statusBanner.getText().toString());
        outState.putString(STATE_COMPANY, textOf(companyNameInput));
        outState.putString(STATE_TAX, textOf(taxCodeInput));
        outState.putString(STATE_ADDR, textOf(addressInput));
        outState.putString(STATE_LICENSE, textOf(licenseUrlInput));
        outState.putString(STATE_CONTACT, textOf(contactNameInput));
        outState.putString(STATE_PHONE, textOf(phoneInput));
    }

    @Override
    protected void onDestroy() {
        if (activeCall != null) {
            activeCall.cancel();
        }
        super.onDestroy();
    }

    private void loadProfile() {
        progressBar.setVisibility(View.VISIBLE);
        errorView.setVisibility(View.GONE);
        activeCall = session.api.getEmployerProfile();
        activeCall.enqueue(new Callback<>() {
            @Override
            public void onResponse(@NonNull Call<JsonObject> call, @NonNull Response<JsonObject> response) {
                progressBar.setVisibility(View.GONE);
                if (response.code() == 401) return;
                if (!response.isSuccessful() || response.body() == null) {
                    errorView.setVisibility(View.VISIBLE);
                    errorView.setText(ApiClient.extractError(response));
                    return;
                }
                JsonObject p = response.body();
                if (!restoredFromState) {
                    companyNameInput.setText(str(p, "companyName"));
                    taxCodeInput.setText(str(p, "taxCode"));
                    addressInput.setText(str(p, "address"));
                    String lic = str(p, "licenseUrl");
                    licenseUrlInput.setText(lic.isEmpty() ? "https://" : lic);
                    contactNameInput.setText(str(p, "contactName"));
                    phoneInput.setText(str(p, "phone"));
                    savedFields = fields();
                }
                String status = str(p, "status");
                boolean verified = p.has("verified") && !p.get("verified").isJsonNull()
                        && p.get("verified").getAsBoolean();
                String reason = str(p, "rejectionReason");

                StringBuilder banner = new StringBuilder();
                banner.append(AppUi.statusLabel(status))
                        .append(verified ? " · Đã xác minh" : " · Chưa xác minh");
                if (!reason.isEmpty()) {
                    banner.append("\nLý do từ chối: ").append(reason);
                }
                statusBanner.setText(banner.toString());
            }

            @Override
            public void onFailure(@NonNull Call<JsonObject> call, @NonNull Throwable t) {
                if (call.isCanceled()) return;
                Log.w(TAG, "Load employer profile failed", t);
                progressBar.setVisibility(View.GONE);
                errorView.setVisibility(View.VISIBLE);
                errorView.setText("Không thể tải hồ sơ doanh nghiệp.");
            }
        });
    }

    private void saveProfile() {
        String companyName = textOf(companyNameInput);
        String taxCode = textOf(taxCodeInput);
        String address = textOf(addressInput);
        String licenseUrl = textOf(licenseUrlInput);
        String contactName = textOf(contactNameInput);
        String phone = textOf(phoneInput);

        if (companyName.isEmpty()) {
            companyNameInput.setError("Bắt buộc nhập tên công ty");
            return;
        }
        if (taxCode.isEmpty()) {
            taxCodeInput.setError("Bắt buộc nhập mã số thuế");
            return;
        }
        if (address.isEmpty()) {
            addressInput.setError("Bắt buộc nhập địa chỉ");
            return;
        }
        if (!AppUi.validLicense(licenseUrl)) {
            licenseUrlInput.setError("Nhập liên kết HTTPS đầy đủ, không chứa tài khoản");
            return;
        }
        if (contactName.length()>150) {
            contactNameInput.setError("Tối đa 150 ký tự");
            return;
        }
        if (!phone.isEmpty() && !phone.matches("\\+?[0-9]{9,15}")) {
            phoneInput.setError("Nhập 9–15 chữ số, có thể bắt đầu bằng +");
            return;
        }
        if (Arrays.equals(savedFields,fields())) {
            Toast.makeText(this,"Chưa có thay đổi",Toast.LENGTH_SHORT).show();
            return;
        }
        if (contactName.isEmpty()) {
            contactNameInput.setError("Bắt buộc nhập người liên hệ");
            return;
        }

        progressBar.setVisibility(View.VISIBLE);
        saveButton.setEnabled(false);
        errorView.setVisibility(View.GONE);

        JsonObject body = new JsonObject();
        body.addProperty("companyName", companyName);
        body.addProperty("taxCode", taxCode);
        body.addProperty("address", address);
        body.addProperty("licenseUrl", licenseUrl);
        body.addProperty("contactName", contactName);
        body.addProperty("phone", phone);

        session.api.updateEmployerProfile(body).enqueue(new Callback<>() {
            @Override
            public void onResponse(@NonNull Call<JsonObject> call, @NonNull Response<JsonObject> response) {
                progressBar.setVisibility(View.GONE);
                saveButton.setEnabled(true);
                if (response.code() == 401) return;
                if (!response.isSuccessful()) {
                    errorView.setVisibility(View.VISIBLE);
                    errorView.setText(ApiClient.extractError(response));
                    return;
                }
                restoredFromState = false;
                Toast.makeText(EmployerProfileActivity.this, "Đã lưu hồ sơ và gửi duyệt xác minh.", Toast.LENGTH_LONG).show();
                loadProfile();
            }

            @Override
            public void onFailure(@NonNull Call<JsonObject> call, @NonNull Throwable t) {
                progressBar.setVisibility(View.GONE);
                saveButton.setEnabled(true);
                errorView.setVisibility(View.VISIBLE);
                errorView.setText("Không thể kết nối máy chủ.");
            }
        });
    }

    private static String textOf(TextInputEditText et) {
        return et.getText() == null ? "" : et.getText().toString().trim();
    }

    private static String str(JsonObject obj, String key) {
        return obj.has(key) && !obj.get(key).isJsonNull() ? obj.get(key).getAsString() : "";
    }
}
