package com.nhomxx.parttime;

import android.content.ContentResolver;
import android.content.ContentValues;
import android.content.Context;
import android.graphics.Bitmap;
import android.graphics.Color;
import android.net.Uri;
import android.os.Build;
import android.os.Environment;
import android.provider.MediaStore;
import android.view.View;
import android.widget.ImageView;

import com.google.zxing.BarcodeFormat;
import com.google.zxing.EncodeHintType;
import com.google.zxing.WriterException;
import com.google.zxing.common.BitMatrix;
import com.google.zxing.qrcode.QRCodeWriter;

import java.io.IOException;
import java.io.OutputStream;
import java.util.Map;

/** Vẽ mã QR ngay trên máy từ chuỗi VietQR do máy chủ tạo. Luôn đen trên nền trắng để app ngân hàng đọc được. */
final class QrCode {
    private static final int SIZE = 720;

    private QrCode() {}

    /** Trả về null khi không có mã, ví dụ sinh viên nhận bằng ví hoặc tiền mặt. */
    static Bitmap draw(String content) {
        if (content.isEmpty()) return null;
        try {
            BitMatrix matrix = new QRCodeWriter().encode(content, BarcodeFormat.QR_CODE, SIZE, SIZE,
                    Map.of(EncodeHintType.MARGIN, 3));
            int[] pixels = new int[SIZE * SIZE];
            for (int y = 0; y < SIZE; y++) {
                for (int x = 0; x < SIZE; x++) pixels[y * SIZE + x] = matrix.get(x, y) ? Color.BLACK : Color.WHITE;
            }
            return Bitmap.createBitmap(pixels, SIZE, SIZE, Bitmap.Config.RGB_565);
        } catch (WriterException e) {
            return null;
        }
    }

    static View view(Context context, Bitmap qr) {
        ImageView image = new ImageView(context);
        image.setImageBitmap(qr);
        image.setAdjustViewBounds(true);
        image.setMaxHeight(Math.round(210 * context.getResources().getDisplayMetrics().density));
        image.setContentDescription("Mã QR chuyển khoản");
        return image;
    }

    /** Từ Android 10 lưu ảnh vào thư viện không cần xin quyền. */
    static boolean canSave() { return Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q; }

    static boolean save(Context context, Bitmap qr, String name) {
        ContentValues values = new ContentValues();
        values.put(MediaStore.Images.Media.DISPLAY_NAME, name + ".png");
        values.put(MediaStore.Images.Media.MIME_TYPE, "image/png");
        values.put(MediaStore.Images.Media.RELATIVE_PATH, Environment.DIRECTORY_PICTURES + "/HakiJob");
        ContentResolver resolver = context.getContentResolver();
        Uri uri = resolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values);
        if (uri == null) return false;
        try (OutputStream out = resolver.openOutputStream(uri)) {
            if (out != null && qr.compress(Bitmap.CompressFormat.PNG, 100, out)) return true;
        } catch (IOException ignored) {
            // Xóa dòng ảnh rỗng ở dưới.
        }
        resolver.delete(uri, null, null);
        return false;
    }
}
