package com.nhomxx.parttime;

import com.google.gson.JsonArray;
import com.google.gson.JsonObject;

import retrofit2.Call;
import retrofit2.http.Body;
import retrofit2.http.DELETE;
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
    Call<JsonObject> me();

    @POST("auth/forgot-password")
    Call<JsonObject> forgotPassword(@Body JsonObject body);

    @POST("auth/reset-password")
    Call<JsonObject> resetPassword(@Body JsonObject body);

    @PATCH("auth/password")
    Call<JsonObject> changePassword(@Body JsonObject body);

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

    @PATCH("admin/jobs/{id}/flag")
    Call<JsonObject> flagJob(@Path("id") int id, @Body JsonObject body);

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

    @DELETE("jobs/{jobId}/shifts/{id}")
    Call<Void> deleteShift(@Path("jobId") int jobId, @Path("id") int id);

    @GET("employer/shifts/{id}/attendance")
    Call<JsonObject> getAttendance(@Path("id") int shiftId);

    @POST("employer/shifts/{id}/approve-clean")
    Call<JsonObject> approveClean(@Path("id") int shiftId);

    @PATCH("employer/attendance/{id}/review")
    Call<JsonObject> reviewAttendance(@Path("id") int id, @Body JsonObject body);

    @PATCH("employer/attendance/{id}/check-out")
    Call<JsonObject> addCheckOut(@Path("id") int id, @Body JsonObject body);

    @GET("employer/payroll")
    Call<JsonObject> getWageSheet(@Query("period") String period);

    @PATCH("employer/payroll/{id}/paid")
    Call<JsonObject> markPaid(@Path("id") int payrollId);

    @POST("shifts/{claimId}/rating")
    Call<JsonObject> rate(@Path("claimId") int claimId, @Body JsonObject body);

    @GET("notifications")
    Call<JsonArray> getNotices();

    @GET("notifications/unread")
    Call<JsonObject> getUnread();

    @PATCH("notifications/{id}/read")
    Call<JsonObject> readNotice(@Path("id") int id);

    @PATCH("notifications/read-all")
    Call<JsonObject> readAllNotices();

    @GET("jobs/{jobId}/comments")
    Call<JsonObject> getComments(@Path("jobId") int jobId);

    @POST("jobs/{jobId}/comments")
    Call<JsonObject> addComment(@Path("jobId") int jobId, @Body JsonObject body);

    @DELETE("comments/{id}")
    Call<Void> deleteComment(@Path("id") int id);

    @POST("comments/{id}/flag")
    Call<JsonObject> flagComment(@Path("id") int id, @Body JsonObject body);

    @GET("admin/comments")
    Call<JsonObject> getFlaggedComments();

    @PATCH("admin/comments/{id}/review")
    Call<JsonObject> reviewComment(@Path("id") int id, @Body JsonObject body);
}
