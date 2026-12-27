package com.nhomxx.parttime;

import android.app.Activity;
import android.content.Intent;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.graphics.Matrix;
import android.media.ExifInterface;
import android.net.Uri;
import android.util.AtomicFile;
import android.view.View;
import android.widget.ImageView;
import android.widget.Toast;
import com.google.android.material.dialog.MaterialAlertDialogBuilder;
import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.util.UUID;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

/** Only app-private, bounded thumbnails are retained. Never retain a document URI. */
public final class PhotoStore {
    private static final int REQUEST = 6402;
    private static final ExecutorService IO = Executors.newSingleThreadExecutor();
    private final Activity host;
    private Callback pending;
    private int bound;

    public interface Callback { void done(byte[] bytes, boolean failed); }

    public PhotoStore(Activity host) { this.host = host; }

    private AtomicFile file(String key) {
        String name = UUID.nameUUIDFromBytes(key.getBytes(StandardCharsets.UTF_8)).toString();
        return new AtomicFile(new File(host.getNoBackupFilesDir(), "photo-" + name));
    }

    public void pick(int pixels, Callback callback) {
        if (pending != null) {
            callback.done(null,true);
            return;
        }
        pending = callback;
        bound = pixels;
        Intent intent = new Intent(Intent.ACTION_OPEN_DOCUMENT)
                .addCategory(Intent.CATEGORY_OPENABLE).setType("image/*")
                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
        try {
            host.startActivityForResult(intent, REQUEST);
        } catch (RuntimeException failure) {
            pending = null;
            callback.done(null,true);
        }
    }

    public boolean result(int code, int status, Intent data) {
        if (code != REQUEST) return false;
        Callback callback = pending;
        pending = null;
        if (callback == null) return true;
        Uri uri = data == null ? null : data.getData();
        if (status != Activity.RESULT_OK || uri == null) callback.done(null,false);
        else {
            final int limit = bound;
            run(() -> thumbnail(uri,limit), callback);
        }
        return true;
    }

    private interface Work { byte[] perform() throws IOException; }

    private void run(Work work, Callback callback) {
        IO.execute(() -> {
            try {
                byte[] result = work.perform();
                deliver(callback,result,false);
            } catch (IOException | RuntimeException | OutOfMemoryError failure) {
                deliver(callback,null,true);
            }
        });
    }

    private void deliver(Callback callback, byte[] bytes, boolean failed) {
        host.runOnUiThread(() -> {
            if (!host.isDestroyed() && !host.isFinishing()) callback.done(bytes, failed);
        });
    }

    public void read(String key, Callback callback) {
        run(() -> {
            AtomicFile photo = file(key);
            return photo.getBaseFile().isFile() ? photo.readFully() : null;
        }, callback);
    }

    public void save(String key, byte[] bytes, Callback callback) {
        run(() -> {
            AtomicFile photo = file(key);
            if (bytes == null) {
                photo.delete();
                if (photo.getBaseFile().exists()) throw new IOException();
            } else {
                FileOutputStream stream = photo.startWrite();
                try {
                    stream.write(bytes);
                    photo.finishWrite(stream);
                } catch (IOException failure) {
                    photo.failWrite(stream);
                    throw failure;
                }
            }
            return bytes;
        }, callback);
    }

    private InputStream open(Uri uri) throws IOException {
        if (!"content".equals(uri.getScheme())) throw new IOException();
        InputStream input = host.getContentResolver().openInputStream(uri);
        if (input == null) throw new IOException();
        return input;
    }

    private byte[] thumbnail(Uri uri, int limit) throws IOException {
        BitmapFactory.Options opts = new BitmapFactory.Options();
        opts.inJustDecodeBounds = true;
        try (InputStream input = open(uri)) {
            BitmapFactory.decodeStream(input,null,opts);
        }
        int max = Math.max(opts.outWidth,opts.outHeight);
        if (opts.outWidth <= 0 || opts.outHeight <= 0 || max > 65536) throw new IOException();
        opts.inSampleSize = 1;
        while (max / opts.inSampleSize > limit) opts.inSampleSize *= 2;
        opts.inJustDecodeBounds = false;
        int orientation = 1;
        try (InputStream input = open(uri)) {
            orientation = new ExifInterface(input).getAttributeInt(ExifInterface.TAG_ORIENTATION,1);
        } catch (IOException ignored) { /* A valid image can lack EXIF. */ }
        Bitmap image;
        try (InputStream input = open(uri)) {
            image = BitmapFactory.decodeStream(input,null,opts);
        }
        if (image == null) throw new IOException();
        Matrix matrix = new Matrix();
        switch (orientation) {
            case 2 -> matrix.setScale(-1,1);
            case 3 -> matrix.setRotate(180);
            case 4 -> matrix.setScale(1,-1);
            case 5 -> { matrix.setRotate(90); matrix.postScale(-1,1); }
            case 6 -> matrix.setRotate(90);
            case 7 -> { matrix.setRotate(270); matrix.postScale(-1,1); }
            case 8 -> matrix.setRotate(270);
        }
        Bitmap output = Bitmap.createBitmap(image,0,0,image.getWidth(),image.getHeight(),matrix,true);
        ByteArrayOutputStream buffer = new ByteArrayOutputStream();
        Bitmap.CompressFormat format = output.hasAlpha() ? Bitmap.CompressFormat.PNG : Bitmap.CompressFormat.JPEG;
        if (!output.compress(format,88,buffer)) throw new IOException();
        return buffer.toByteArray();
    }

    void bind(ImageView view, String key, int placeholder) {
        Object tag = new Object();
        view.setTag(tag);
        view.setImageResource(placeholder);
        view.setVisibility(placeholder == 0 ? View.GONE : View.VISIBLE);
        IO.execute(() -> {
            Bitmap image = BitmapFactory.decodeFile(file(key).getBaseFile().getPath());
            if (image == null) return;
            host.runOnUiThread(() -> {
                if (view.getTag() == tag && !host.isDestroyed()) {
                    view.setImageBitmap(image);
                    view.setVisibility(View.VISIBLE);
                }
            });
        });
    }

    void edit(String key, String title, int pixels, Runnable refresh) {
        boolean existing = file(key).getBaseFile().isFile();
        Callback saved = (bytes,error) -> {
            if (error) error();
            else refresh.run();
        };
        new MaterialAlertDialogBuilder(host).setTitle(title)
                .setMessage("Ảnh chỉ hiện trên thiết bị này.")
                .setNegativeButton("Hủy",null)
                .setNeutralButton(existing ? "Xóa ảnh" : null, (d,w) -> save(key,null,saved))
                .setPositiveButton(existing ? "Đổi ảnh" : "Chọn ảnh", (d,w) ->
                        pick(pixels, (bytes,failed) -> {
                            if (failed) error();
                            else if (bytes != null) save(key,bytes,saved);
                        })).show();
    }

    void error() {
        Toast.makeText(host,"Không thể xử lý ảnh. Vui lòng thử lại.", Toast.LENGTH_SHORT).show();
    }
}
