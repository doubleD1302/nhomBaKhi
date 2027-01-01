package com.nhomxx.parttime;

import android.Manifest;
import android.content.Context;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.location.Address;
import android.location.Geocoder;
import android.location.LocationManager;
import android.net.Uri;
import android.os.Handler;
import android.os.Looper;
import android.os.SystemClock;
import android.view.Gravity;
import android.view.MotionEvent;
import android.view.View;
import android.widget.EditText;
import android.widget.FrameLayout;
import android.widget.ImageView;
import android.widget.LinearLayout;
import android.widget.TextView;

import androidx.core.content.ContextCompat;
import androidx.core.location.LocationManagerCompat;
import androidx.core.os.CancellationSignal;

import com.google.android.material.button.MaterialButton;

import org.osmdroid.config.Configuration;
import org.osmdroid.events.MapEventsReceiver;
import org.osmdroid.tileprovider.tilesource.XYTileSource;
import org.osmdroid.util.GeoPoint;
import org.osmdroid.views.MapView;
import org.osmdroid.views.overlay.MapEventsOverlay;

import java.io.File;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/** The map centre is the pin. A viewport alone is never a selected job site. */
final class JobLocation {
    private final EmployerJobsActivity host;
    private final LinearLayout panel;
    private final EditText address;
    private final TextView status;
    private final MaterialButton maps;
    private final MapView map;
    private final Handler handler = new Handler(Looper.getMainLooper());
    private final ExecutorService lookups = Executors.newFixedThreadPool(2);
    private final ArrayList<CancellationSignal> requests = new ArrayList<>();
    private boolean active, moved, searching;
    private int generation;
    private GeoPoint pin;
    private String suggested = "";
    private final Runnable settle = () -> select(new GeoPoint(mapCenter()), true);

    private org.osmdroid.api.IGeoPoint mapCenter() { return map.getMapCenter(); }

    JobLocation(EmployerJobsActivity host, LinearLayout panel) {
        this.host = host;
        this.panel = panel;
        status = JobEditor.label(host,"Chạm hoặc kéo bản đồ để ghim",13);
        LinearLayout search = new LinearLayout(host);
        search.setGravity(Gravity.CENTER_VERTICAL);
        panel.addView(search,-1,-2);
        LinearLayout field = new LinearLayout(host);
        search.addView(field,new LinearLayout.LayoutParams(0,-2,1));
        address = AppUi.addField(field,"Địa chỉ hoặc tọa độ");
        address.setSingleLine(false);
        address.setHorizontallyScrolling(false);
        address.setMaxLines(3);
        address.setImeOptions(android.view.inputmethod.EditorInfo.IME_ACTION_SEARCH);
        address.setOnEditorActionListener((v,action,event) -> {
            if (action != android.view.inputmethod.EditorInfo.IME_ACTION_SEARCH) return false;
            search();
            return true;
        });
        MaterialButton find = JobEditor.button(host,"Tìm",false);
        find.setMinWidth(0);
        find.setMinimumWidth(0);
        find.setOnClickListener(v -> search());
        search.addView(find);

        File cache = new File(host.getCacheDir(),"job-map");
        Configuration.getInstance().setOsmdroidBasePath(cache);
        Configuration.getInstance().setOsmdroidTileCache(new File(cache,"tiles"));
        Configuration.getInstance().setUserAgentValue("HakiJobAdmin/" + BuildConfig.VERSION_NAME + " (" + host.getPackageName() + "; " + ApiClient.SITE + ")");
        Configuration.getInstance().setExpirationExtendedDuration(7L*24*3600*1000);
        FrameLayout frame = new FrameLayout(host);
        panel.addView(frame,new LinearLayout.LayoutParams(-1,0,1));
        map = new MapView(host);
        map.setTileSource(new XYTileSource("OpenStreetMap",1,19,256,".png",
                new String[]{"https://tile.openstreetmap.org/"},"© OpenStreetMap contributors"));
        map.setMultiTouchControls(true);
        map.setMinZoomLevel(3.0);
        map.setMaxZoomLevel(19.0);
        map.setVerticalMapRepetitionEnabled(false);
        map.setTilesScaledToDpi(true);
        map.getController().setZoom(5.0);
        map.getController().setCenter(new GeoPoint(16.05,107.9));
        frame.setBackgroundResource(R.drawable.surface_card);
        frame.setClipToOutline(true);
        frame.addView(map,-1,-1);
        ImageView marker = new ImageView(host);
        marker.setImageResource(R.drawable.job_pin);
        marker.setTranslationY(-dp(24));
        marker.setContentDescription("Ghim địa điểm làm việc");
        frame.addView(marker,new FrameLayout.LayoutParams(dp(38),dp(48),Gravity.CENTER));
        TextView credit = new TextView(host);
        credit.setText("© OpenStreetMap contributors");
        credit.setTextSize(11);
        credit.setTextColor(0xff12304a);
        credit.setBackgroundColor(0xeaffffff);
        credit.setPadding(dp(4),dp(3),dp(4),dp(3));
        credit.setOnClickListener(v -> open("https://www.openstreetmap.org/copyright"));
        frame.addView(credit,new FrameLayout.LayoutParams(-2,-2,Gravity.BOTTOM|Gravity.START));
        map.getOverlays().add(new MapEventsOverlay(new MapEventsReceiver() {
            @Override public boolean singleTapConfirmedHelper(GeoPoint p) { go(p,true); return true; }
            @Override public boolean longPressHelper(GeoPoint p) { go(p,true); return true; }
        }));
        map.setOnTouchListener((view,event) -> {
            if (event.getActionMasked() == MotionEvent.ACTION_MOVE) {
                if (!moved) { invalidatePending(); moved=true; }
                status.setText("Thả để đặt ghim");
            }
            if (moved && event.getActionMasked() == MotionEvent.ACTION_UP) {
                handler.removeCallbacks(settle);
                handler.postDelayed(settle,350);
            }
            return false;
        });
        map.addMapListener(new org.osmdroid.events.MapListener() {
            @Override public boolean onScroll(org.osmdroid.events.ScrollEvent e) { changed(); return false; }
            @Override public boolean onZoom(org.osmdroid.events.ZoomEvent e) { changed(); return false; }
            private void changed() {
                if (!active || !moved) return;
                handler.removeCallbacks(settle);
                handler.postDelayed(settle,350);
            }
        });
        status.setPadding(0,dp(6),0,0);
        status.setAccessibilityLiveRegion(View.ACCESSIBILITY_LIVE_REGION_POLITE);
        panel.addView(status);
        LinearLayout actions = new LinearLayout(host);
        panel.addView(actions,-1,-2);
        MaterialButton locate = JobEditor.button(host,"Vị trí của tôi",false);
        locate.setOnClickListener(v -> locate(true));
        actions.addView(locate,new LinearLayout.LayoutParams(0,-2,1));
        maps = JobEditor.button(host,"Google Maps ↗",false);
        maps.setEnabled(false);
        maps.setOnClickListener(v -> openMaps());
        actions.addView(maps,new LinearLayout.LayoutParams(0,-2,1));
    }

    private int dp(int n) { return Math.round(host.getResources().getDisplayMetrics().density*n); }

    void resume() {
        active=true;
        map.onResume();
    }

    void enter() {
        resume();
        if (pin == null) locate(true);
    }

    void pause() {
        active=false;
        invalidatePending();
        map.onPause();
    }

    void close() {
        pause();
        lookups.shutdownNow();
    }

    private void invalidatePending() {
        generation++;
        searching=false;
        handler.removeCallbacksAndMessages(null);
        for (CancellationSignal signal : requests) signal.cancel();
        requests.clear();
    }

    boolean granted() {
        return ContextCompat.checkSelfPermission(host,Manifest.permission.ACCESS_COARSE_LOCATION)==PackageManager.PERMISSION_GRANTED ||
               ContextCompat.checkSelfPermission(host,Manifest.permission.ACCESS_FINE_LOCATION)==PackageManager.PERMISSION_GRANTED;
    }

    void locate(boolean requestPermission) {
        if (!active) return;
        invalidatePending();
        if (!granted()) {
            status.setText("Chưa cấp vị trí · Chạm bản đồ để ghim");
            if (requestPermission) host.askLocation();
            return;
        }
        LocationManager manager=(LocationManager)host.getSystemService(Context.LOCATION_SERVICE);
        if (manager==null || !LocationManagerCompat.isLocationEnabled(manager)) {
            status.setText("Định vị đang tắt · Chọn trực tiếp trên bản đồ");
            return;
        }
        final int ticket=generation;
        status.setText("Đang định vị…");
        for (String provider : new String[]{LocationManager.NETWORK_PROVIDER,LocationManager.GPS_PROVIDER}) {
            try {
                if (!manager.isProviderEnabled(provider)) continue;
                CancellationSignal signal = new CancellationSignal();
                requests.add(signal);
                LocationManagerCompat.getCurrentLocation(manager,provider,signal,ContextCompat.getMainExecutor(host),loc -> {
                    if (ticket!=generation || loc==null ||
                            SystemClock.elapsedRealtimeNanos()-loc.getElapsedRealtimeNanos()>120_000_000_000L) return;
                    go(new GeoPoint(loc),true);
                });
            } catch (SecurityException | IllegalArgumentException ignored) { /* Coarse-only access. */ }
        }
        handler.postDelayed(() -> {
            if (ticket!=generation) return;
            invalidatePending();
            status.setText("Chưa định vị được · Tìm địa chỉ hoặc chạm bản đồ");
        },requests.isEmpty()?0:12000);
    }

    private void go(GeoPoint p,boolean reverse) {
        if (!active) return;
        moved=false;
        map.getController().setZoom(17.0);
        map.getController().setCenter(p);
        select(p,reverse);
    }

    private void select(GeoPoint p,boolean reverse) {
        invalidatePending();
        moved=false;
        pin=p;
        maps.setEnabled(true);
        status.setText(coordinates()+"  ·  Kéo để chỉnh");
        if (reverse && (text().isEmpty() || text().equals(suggested))) {
            address.setText("");
            suggested="";
            lookup(null);
        }
    }

    String text() { return address.getText().toString().trim(); }
    String coordinates() { return pin==null?"":String.format(Locale.US,"%.6f, %.6f",pin.getLatitude(),pin.getLongitude()); }
    GeoPoint pin() { return pin; }

    boolean validate() {
        if (moved) select(new GeoPoint(mapCenter()),true);
        if (pin==null) { status.setText("Chạm bản đồ để xác nhận địa điểm"); return false; }
        if (searching) { status.setText("Đang tìm địa chỉ…"); return false; }
        if (text().isEmpty() || pair(text())!=null || text().matches("[+\\d.,\\s-]+,[+\\d.,\\s-]+")) {
            address.setError("Nhập địa chỉ để ứng viên dễ tìm");
            address.requestFocus();
            return false;
        }
        return true;
    }

    private static GeoPoint pair(String value) {
        Matcher m = Pattern.compile("^([+-]?\\d+(?:\\.\\d+)?)\\s*,\\s*([+-]?\\d+(?:\\.\\d+)?)$").matcher(value);
        if (!m.matches()) return null;
        double lat=Double.parseDouble(m.group(1)),lon=Double.parseDouble(m.group(2));
        return Math.abs(lat)<=85.05112878 && Math.abs(lon)<=180 ? new GeoPoint(lat,lon) : null;
    }

    private void search() {
        String value=text();
        if (value.isEmpty()) {address.setError("Nhập địa chỉ cần tìm");return;}
        JobEditor.hideKeyboard(host);
        GeoPoint p=pair(value);
        if (p!=null) {address.setText("");go(p,true);return;}
        if (value.matches("[+\\d.,\\s-]+")) {address.setError("Tọa độ không hợp lệ");return;}
        invalidatePending();
        searching=true;
        pin=null;
        maps.setEnabled(false);
        status.setText("Đang tìm địa chỉ…");
        final int ticket=generation;
        handler.postDelayed(() -> {
            if (ticket==generation && searching) {
                invalidatePending();
                status.setText("Không tìm thấy · Chạm bản đồ để ghim");
            }
        },12000);
        lookup(value);
    }

    private void lookup(String query) {
        int ticket=generation;
        GeoPoint current=pin;
        String original=text();
        lookups.execute(() -> {
            Address result=null;
            try {
                Geocoder geocoder=new Geocoder(host.getApplicationContext(),new Locale("vi","VN"));
                List<Address> hits=query==null ? geocoder.getFromLocation(current.getLatitude(),current.getLongitude(),1)
                        : geocoder.getFromLocationName(query,1);
                if (hits!=null && !hits.isEmpty()) result=hits.get(0);
            } catch (Exception ignored) { /* Geocoder may be absent on emulators. */ }
            Address hit=result;
            host.runOnUiThread(() -> {
                if (!active || ticket!=generation) return;
                searching=false;
                if (!original.equals(text())) {
                    if (query!=null) status.setText("Địa chỉ đã đổi · Nhấn Tìm lại");
                    return;
                }
                if (query!=null) {
                    if (hit==null || !hit.hasLatitude() || !hit.hasLongitude()) {
                        status.setText("Không tìm thấy · Chọn điểm trên bản đồ");
                        return;
                    }
                    go(new GeoPoint(hit.getLatitude(),hit.getLongitude()),false);
                }
                if (hit!=null && hit.getAddressLine(0)!=null) {
                    suggested=hit.getAddressLine(0);
                    address.setText(suggested);
                }
            });
        });
    }

    void openMaps() {
        if (moved) select(new GeoPoint(mapCenter()),true);
        if (pin!=null) open("https://www.google.com/maps/search/?api=1&query="+Uri.encode(coordinates().replace(" ","")));
    }

    private void open(String url) {
        try {host.startActivity(new Intent(Intent.ACTION_VIEW,Uri.parse(url)));}
        catch (android.content.ActivityNotFoundException unavailable) {host.showToast("Chưa có ứng dụng mở bản đồ.");}
    }
}
