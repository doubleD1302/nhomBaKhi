package com.nhomxx.parttime;

import com.google.gson.JsonArray;
import com.google.gson.JsonObject;

import retrofit2.Call;
import retrofit2.http.Body;
import retrofit2.http.GET;
import retrofit2.http.PATCH;
import retrofit2.http.POST;
import retrofit2.http.Path;
import retrofit2.http.Query;

public interface ApiService {
    @POST("auth/login")
    Call<JsonObject> login(@Body JsonObject body);

    @POST("auth/register")
    Call<JsonObject> register(@Body JsonObject body);

    @GET("auth/me")
    Call<JsonObject> getMe();

    @GET("jobs/categories")
    Call<JsonArray> getCategories();

    @GET("admin/dashboard")
    Call<JsonObject> getAdminDashboard();

    @POST("admin/categories")
    Call<JsonObject> createCategory(@Body JsonObject body);

    @GET("admin/employers")
    Call<JsonObject> getAdminEmployers(@Query("status") String status);

    @PATCH("admin/employers/{id}/review")
    Call<JsonObject> reviewEmployer(@Path("id") int id, @Body JsonObject body);

    @GET("admin/jobs")
    Call<JsonObject> getAdminJobs(@Query("status") String status);

    @PATCH("admin/jobs/{id}/review")
    Call<JsonObject> reviewJob(@Path("id") int id, @Body JsonObject body);

    @GET("admin/reports")
    Call<JsonObject> getAdminReports(@Query("status") String status);

    @PATCH("admin/reports/{id}/review")
    Call<JsonObject> reviewReport(@Path("id") int id, @Body JsonObject body);

    @GET("admin/time-records")
    Call<JsonObject> getAdminTimeRecords();

    @PATCH("admin/time-records/{id}/review")
    Call<JsonObject> reviewTimeRecord(@Path("id") int id, @Body JsonObject body);

    @GET("admin/analytics")
    Call<JsonObject> getAdminAnalytics();

    @GET("admin/payroll")
    Call<JsonObject> getAdminPayroll(@Query("period") String period);

    @POST("admin/payroll/calculate")
    Call<JsonObject> calculatePayroll(@Body JsonObject body);

    @PATCH("admin/payroll/{id}/approve")
    Call<JsonObject> approvePayroll(@Path("id") int id);

    @GET("employer/profile")
    Call<JsonObject> getEmployerProfile();

    @PATCH("employer/profile")
    Call<JsonObject> updateEmployerProfile(@Body JsonObject body);

    @GET("jobs/employer/mine")
    Call<JsonArray> getMyJobs();

    @POST("jobs")
    Call<JsonObject> createJob(@Body JsonObject body);

    @GET("shifts")
    Call<JsonArray> getEmployerShifts();

    @POST("jobs/{jobId}/shifts")
    Call<JsonObject> createShift(@Path("jobId") int jobId, @Body JsonObject body);

    @GET("employer/applications")
    Call<JsonArray> getEmployerApplications();

    @PATCH("employer/applications/{id}")
    Call<JsonObject> reviewEmployerApplication(@Path("id") int id, @Body JsonObject body);
}
