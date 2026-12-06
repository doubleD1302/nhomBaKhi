package com.nhomxx.parttime;

import android.app.Activity;
import android.content.Context;
import android.content.Intent;
import android.widget.Toast;

import com.google.gson.JsonElement;
import com.google.gson.JsonObject;
import com.google.gson.JsonParser;

import java.util.concurrent.TimeUnit;

import okhttp3.OkHttpClient;
import okhttp3.Request;
import okhttp3.ResponseBody;
import retrofit2.Response;
import retrofit2.Retrofit;
import retrofit2.converter.gson.GsonConverterFactory;

public final class ApiClient {
    private static String currentBaseUrl;
    private static ApiService cachedService;

    private ApiClient() {
    }

    public static synchronized ApiService getService(Context context) {
        Session session = new Session(context);
        String baseUrl = session.getApiBaseUrl();
        if (cachedService == null || !baseUrl.equals(currentBaseUrl)) {
            currentBaseUrl = baseUrl;
            OkHttpClient client = new OkHttpClient.Builder()
                    .connectTimeout(90, TimeUnit.SECONDS)
                    .readTimeout(90, TimeUnit.SECONDS)
                    .writeTimeout(90, TimeUnit.SECONDS)
                    .addInterceptor(chain -> {
                        Request original = chain.request();
                        String token = new Session(context).getToken();
                        Request.Builder builder = original.newBuilder()
                                .header("Accept", "application/json");
                        if (token != null && !token.isEmpty()) {
                            builder.header("Authorization", "Bearer " + token);
                        }
                        return chain.proceed(builder.build());
                    })
                    .build();

            Retrofit retrofit = new Retrofit.Builder()
                    .baseUrl(baseUrl)
                    .client(client)
                    .addConverterFactory(GsonConverterFactory.create())
                    .build();
            cachedService = retrofit.create(ApiService.class);
        }
        return cachedService;
    }

    public static synchronized void reset() {
        cachedService = null;
        currentBaseUrl = null;
    }

    public static String extractError(Response<?> response) {
        if (response == null) {
            return "Không nhận được phản hồi từ máy chủ.";
        }
        try (ResponseBody errorBody = response.errorBody()) {
            if (errorBody != null) {
                String raw = errorBody.string();
                if (!raw.isEmpty()) {
                    JsonElement parsed = JsonParser.parseString(raw);
                    if (parsed.isJsonObject()) {
                        JsonObject obj = parsed.getAsJsonObject();
                        if (obj.has("loi") && !obj.get("loi").isJsonNull()) {
                            return obj.get("loi").getAsString();
                        }
                    }
                }
            }
        } catch (Exception ignored) {
        }
        return "Yêu cầu thất bại (mã " + response.code() + ").";
    }

    public static void handleUnauthorized(Activity activity) {
        new Session(activity).clear();
        Toast.makeText(activity, "Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.", Toast.LENGTH_LONG).show();
        Intent intent = new Intent(activity, MainActivity.class);
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TASK);
        activity.startActivity(intent);
        activity.finish();
    }
}
