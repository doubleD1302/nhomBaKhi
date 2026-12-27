package com.nhomxx.parttime;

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
    private ApiClient() {}

    static ApiService create(String baseUrl, String token, Runnable onUnauthorized, Runnable onChange) {
        OkHttpClient client = new OkHttpClient.Builder()
                .followRedirects(false)
                .followSslRedirects(false)
                .connectTimeout(90, TimeUnit.SECONDS)
                .readTimeout(90, TimeUnit.SECONDS)
                .writeTimeout(90, TimeUnit.SECONDS)
                .addInterceptor(chain -> {
                    Request request = chain.request().newBuilder()
                            .header("Accept", "application/json")
                            .header("Authorization", "Bearer " + token)
                            .build();
                    okhttp3.Response response = chain.proceed(request);
                    if (response.code() == 401) onUnauthorized.run();
                    if (response.isSuccessful() && !"GET".equals(request.method())) onChange.run();
                    return response;
                }).build();
        return new Retrofit.Builder()
                .baseUrl(baseUrl)
                .client(client)
                .addConverterFactory(GsonConverterFactory.create())
                .build().create(ApiService.class);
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
}
