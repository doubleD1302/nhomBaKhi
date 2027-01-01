package com.nhomxx.parttime;

import android.content.Context;
import android.content.SharedPreferences;
import android.security.keystore.KeyGenParameterSpec;
import android.security.keystore.KeyProperties;
import android.util.Base64;
import android.util.Log;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.security.GeneralSecurityException;
import java.security.KeyStore;

import javax.crypto.Cipher;
import javax.crypto.KeyGenerator;
import javax.crypto.SecretKey;
import javax.crypto.spec.GCMParameterSpec;

/** Lưu token đăng nhập, mã hóa bằng khóa nằm trong Android Keystore. Không lưu mật khẩu. */
final class TokenStore {
    private static final String TAG = "NhomBaKhi_TokenStore";
    private static final String KEYSTORE = "AndroidKeyStore", ALIAS = "hakijob_admin_token";
    private static final String CIPHER = "AES/GCM/NoPadding", TOKEN = "token";
    private static final int IV_BYTES = 12, TAG_BITS = 128;

    private final SharedPreferences prefs;

    TokenStore(Context context) {
        prefs = context.getApplicationContext().getSharedPreferences("account", Context.MODE_PRIVATE);
    }

    /** Trả về chuỗi rỗng khi chưa đăng nhập hoặc khóa trên máy không còn dùng được. */
    String read() {
        String saved = prefs.getString(TOKEN, "");
        if (saved.isEmpty()) return "";
        try {
            byte[] data = Base64.decode(saved, Base64.NO_WRAP);
            Cipher cipher = Cipher.getInstance(CIPHER);
            cipher.init(Cipher.DECRYPT_MODE, key(), new GCMParameterSpec(TAG_BITS, data, 0, IV_BYTES));
            return new String(cipher.doFinal(data, IV_BYTES, data.length - IV_BYTES), StandardCharsets.UTF_8);
        } catch (GeneralSecurityException | IOException | RuntimeException unusable) {
            Log.w(TAG, "Saved session cannot be read", unusable);
            clear();
            return "";
        }
    }

    /** Lưu không được thì phiên hiện tại vẫn dùng bình thường, lần mở sau phải đăng nhập lại. */
    void write(String token) {
        try {
            Cipher cipher = Cipher.getInstance(CIPHER);
            cipher.init(Cipher.ENCRYPT_MODE, key());
            byte[] iv = cipher.getIV(), body = cipher.doFinal(token.getBytes(StandardCharsets.UTF_8));
            byte[] data = new byte[iv.length + body.length];
            System.arraycopy(iv, 0, data, 0, iv.length);
            System.arraycopy(body, 0, data, iv.length, body.length);
            prefs.edit().putString(TOKEN, Base64.encodeToString(data, Base64.NO_WRAP)).apply();
        } catch (GeneralSecurityException | IOException | RuntimeException failure) {
            Log.w(TAG, "Session cannot be saved", failure);
            clear();
        }
    }

    void clear() { prefs.edit().remove(TOKEN).apply(); }

    private static SecretKey key() throws GeneralSecurityException, IOException {
        KeyStore store = KeyStore.getInstance(KEYSTORE);
        store.load(null);
        if (store.getKey(ALIAS, null) instanceof SecretKey existing) return existing;
        KeyGenerator generator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, KEYSTORE);
        generator.init(new KeyGenParameterSpec.Builder(ALIAS,
                KeyProperties.PURPOSE_ENCRYPT | KeyProperties.PURPOSE_DECRYPT)
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE).build());
        return generator.generateKey();
    }
}
