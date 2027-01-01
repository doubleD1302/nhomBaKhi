package com.nhomxx.parttime;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertNull;

import com.google.gson.JsonObject;

import org.junit.Rule;
import org.junit.Test;

import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.atomic.AtomicInteger;

import okhttp3.mockwebserver.MockResponse;
import okhttp3.mockwebserver.MockWebServer;
import retrofit2.Response;

public class ApiClientTest {
    @Rule public final MockWebServer server = new MockWebServer();
    private final List<String> rejected = new ArrayList<>();
    private final AtomicInteger changes = new AtomicInteger();
    private String token = "";

    private ApiService api() {
        return ApiClient.create(server.url("/api/").toString(), () -> token, rejected::add, changes::incrementAndGet);
    }

    @Test public void wrongPasswordDoesNotEndASession() throws Exception {
        server.enqueue(new MockResponse().setResponseCode(401).setBody("{\"loi\":\"Email hoặc mật khẩu không đúng\"}"));
        Response<JsonObject> response = api().login(new JsonObject()).execute();
        assertEquals("Email hoặc mật khẩu không đúng", ApiClient.extractError(response));
        assertNull(server.takeRequest().getHeader("Authorization"));
        assertEquals(0, rejected.size());
    }

    @Test public void newTokenIsUsedAfterPasswordChange() throws Exception {
        ApiService api = api();
        token = "first";
        server.enqueue(new MockResponse().setBody("{\"token\":\"second\"}"));
        token = api.changePassword(new JsonObject()).execute().body().get("token").getAsString();
        server.enqueue(new MockResponse().setResponseCode(401).setBody("{}"));
        api.me().execute();
        assertEquals("Bearer first", server.takeRequest().getHeader("Authorization"));
        assertEquals("Bearer second", server.takeRequest().getHeader("Authorization"));
        assertEquals(List.of("second"), rejected);
        assertEquals(1, changes.get());
    }
}
