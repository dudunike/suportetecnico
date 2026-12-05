package com.suporteml.app;

import android.Manifest;
import android.app.Activity;
import android.app.AlertDialog;
import android.app.admin.DevicePolicyManager;
import android.content.ClipData;
import android.content.ClipboardManager;
import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.graphics.Color;
import android.media.projection.MediaProjectionManager;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.provider.Settings;
import android.util.TypedValue;
import android.view.Gravity;
import android.view.View;
import android.widget.LinearLayout;
import android.widget.TextView;
import android.widget.Toast;

import java.io.File;
import java.util.Arrays;
import java.util.Comparator;

public class MainActivity extends Activity {

    private static final int REQ_CAPTURE = 1001;
    private static final int REQ_PERMS = 1002;

    private final Handler h = new Handler(Looper.getMainLooper());

    private TextView tvCode, tvNet, tvCap, tvAcc, tvOver, tvAdmin, tvNoRecs, tvCodeHint;
    private TextView btnConnect, btnStop, btnCopy;
    private TextView tvLogo, tvKicker, tvTitle, tvDesc;
    private LinearLayout recList;
    private MediaProjectionManager mpm;

    private boolean tickStarted = false;

    private final Runnable ticker = new Runnable() {
        @Override
        public void run() {
            render();
            h.postDelayed(this, 1000);
        }
    };

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        setContentView(R.layout.activity_main);
        mpm = (MediaProjectionManager) getSystemService(MEDIA_PROJECTION_SERVICE);

        tvCode = findViewById(R.id.tvCode);
        tvCodeHint = findViewById(R.id.tvCodeHint);
        tvLogo = findViewById(R.id.tvLogo);
        tvKicker = findViewById(R.id.tvKicker);
        tvTitle = findViewById(R.id.tvTitle);
        tvDesc = findViewById(R.id.tvDesc);
        tvNet = findViewById(R.id.tvNet);
        tvCap = findViewById(R.id.tvCap);
        tvAcc = findViewById(R.id.tvAcc);
        tvOver = findViewById(R.id.tvOver);
        tvAdmin = findViewById(R.id.tvAdmin);
        tvNoRecs = findViewById(R.id.tvNoRecs);
        recList = findViewById(R.id.recList);
        btnConnect = findViewById(R.id.btnConnect);
        btnStop = findViewById(R.id.btnStop);
        btnCopy = findViewById(R.id.btnCopy);

        tvCode.setText(formatCode(Prefs.code(this)));
        tvCodeHint.setText("Informe este código ao atendente");
        applyBrand();
        Brand.refresh(this);
        h.postDelayed(this::applyBrand, 1800);
        handleDeepLink(getIntent());

        btnCopy.setOnClickListener(v -> {
            ClipboardManager cm = (ClipboardManager) getSystemService(Context.CLIPBOARD_SERVICE);
            cm.setPrimaryClip(ClipData.newPlainText("codigo", Prefs.code(this)));
            Toast.makeText(this, "Código copiado", Toast.LENGTH_SHORT).show();
        });

        btnConnect.setOnClickListener(v -> onConnect());

        btnStop.setOnClickListener(v -> {
            stopService(new Intent(this, SupportService.class));
            Toast.makeText(this, "Atendimento encerrado", Toast.LENGTH_SHORT).show();
            h.postDelayed(this::render, 400);
        });

        findViewById(R.id.btnAcc).setOnClickListener(v -> {
            try {
                startActivity(new Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS));
            } catch (Exception e) {
                Toast.makeText(this, "Abra Configurações > Acessibilidade", Toast.LENGTH_LONG).show();
            }
        });

        findViewById(R.id.btnOver).setOnClickListener(v -> {
            if (Build.VERSION.SDK_INT >= 23) {
                Intent i = new Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                        Uri.parse("package:" + getPackageName()));
                startActivity(i);
            }
        });

        findViewById(R.id.btnAdmin).setOnClickListener(v -> {
            DevicePolicyManager dpm = (DevicePolicyManager) getSystemService(DEVICE_POLICY_SERVICE);
            ComponentName admin = new ComponentName(this, AdminReceiver.class);
            if (!dpm.isAdminActive(admin)) {
                Intent i = new Intent(DevicePolicyManager.ACTION_ADD_DEVICE_ADMIN);
                i.putExtra(DevicePolicyManager.EXTRA_DEVICE_ADMIN, admin);
                i.putExtra(DevicePolicyManager.EXTRA_ADD_EXPLANATION,
                        "Permite ao suporte bloquear a tela do aparelho durante o atendimento.");
                startActivity(i);
            } else {
                Toast.makeText(this, "Administrador já está ativo", Toast.LENGTH_SHORT).show();
            }
        });

        findViewById(R.id.btnSettings).setOnClickListener(v ->
                startActivity(new Intent(this, SettingsActivity.class)));

        if (Build.VERSION.SDK_INT >= 33) {
            if (checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                requestPermissions(new String[]{Manifest.permission.POST_NOTIFICATIONS}, 2001);
            }
        }
    }

    private void applyBrand() {
        try {
            tvLogo.setText(Brand.logo(this));
            tvKicker.setText(Brand.subtitle(this));
            tvTitle.setText(Brand.name(this));
            tvDesc.setText(Brand.tagline(this));
            int accent = Brand.accent(this);
            tvKicker.setTextColor(accent);
            btnCopy.setTextColor(accent);
            tvTitle.setTextColor(Brand.dark(this));
            android.graphics.drawable.Drawable d = btnConnect.getBackground();
            if (d != null) {
                d = d.mutate();
                d.setTint(accent);
                btnConnect.setBackground(d);
            }
        } catch (Exception ignored) {
        }
    }

    private void handleDeepLink(Intent it) {
        if (it == null || it.getData() == null) return;
        Uri u = it.getData();
        if (!"suporteml".equals(u.getScheme())) return;
        String c = u.getQueryParameter("c");
        if (c == null) return;
        c = c.replaceAll("\\D", "");
        if (c.length() > 6) c = c.substring(0, 6);
        if (c.length() < 4) return;
        Prefs.setCode(this, c);
        tvCode.setText(formatCode(c));
        it.setData(null);
        h.postDelayed(this::onConnect, 400);
    }

    @Override
    protected void onNewIntent(Intent intent) {
        super.onNewIntent(intent);
        setIntent(intent);
        handleDeepLink(intent);
    }

    private String formatCode(String c) {        if (c == null) return "";
        if (c.length() == 6) return c.substring(0, 3) + " " + c.substring(3);
        return c;
    }

    private void onConnect() {
        boolean needAudio = checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED;
        boolean needNotif = Build.VERSION.SDK_INT >= 33
                && checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED;
        if (needAudio || needNotif) {
            java.util.ArrayList<String> perms = new java.util.ArrayList<>();
            if (needAudio) perms.add(Manifest.permission.RECORD_AUDIO);
            if (needNotif) perms.add(Manifest.permission.POST_NOTIFICATIONS);
            requestPermissions(perms.toArray(new String[0]), REQ_PERMS);
            return;
        }
        startCaptureIntent();
    }

    private void startCaptureIntent() {
        if (SupportService.running) {
            stopService(new Intent(this, SupportService.class));
        }
        try {
            startActivityForResult(mpm.createScreenCaptureIntent(), REQ_CAPTURE);
        } catch (Exception e) {
            Toast.makeText(this, "Não foi possível pedir a captura de tela", Toast.LENGTH_LONG).show();
        }
    }

    @Override
    public void onRequestPermissionsResult(int requestCode, String[] permissions, int[] grantResults) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults);
        if (requestCode == REQ_PERMS) {
            startCaptureIntent();
        }
    }

    @Override
    protected void onActivityResult(int requestCode, int resultCode, Intent data) {
        super.onActivityResult(requestCode, resultCode, data);
        if (requestCode == REQ_CAPTURE) {
            if (resultCode == RESULT_OK && data != null) {
                Intent svc = new Intent(this, SupportService.class);
                svc.putExtra("resultCode", resultCode);
                svc.putExtra("data", data);
                if (Build.VERSION.SDK_INT >= 26) startForegroundService(svc);
                else startService(svc);
                Toast.makeText(this, "Conectando ao atendente...", Toast.LENGTH_SHORT).show();
                h.postDelayed(this::render, 800);
            } else {
                Toast.makeText(this, "Captura não autorizada", Toast.LENGTH_SHORT).show();
            }
        }
    }

    @Override
    protected void onResume() {
        super.onResume();
        if (!tickStarted) {
            tickStarted = true;
            h.post(ticker);
        }
        loadRecordings();
        render();
    }

    @Override
    protected void onPause() {
        super.onPause();
        tickStarted = false;
        h.removeCallbacks(ticker);
    }

    private void paint(TextView v, boolean ok, String on, String off) {
        v.setText(ok ? on : off);
        v.setTextColor(Color.parseColor(ok ? "#00A650" : "#9AA4B2"));
    }

    private void render() {
        boolean running = SupportService.running;
        boolean conn = SupportService.connected;

        if (conn) {
            tvNet.setText("Conectado ao atendente");
            tvNet.setTextColor(Color.parseColor("#00A650"));
        } else if (running) {
            tvNet.setText("Conectando... (" + SupportService.status + ")");
            tvNet.setTextColor(Color.parseColor("#F5A623"));
        } else {
            tvNet.setText("Fora do atendimento");
            tvNet.setTextColor(Color.parseColor("#9AA4B2"));
        }

        paint(tvCap, running, "Captura de tela ativa", "Captura de tela parada");
        paint(tvAcc, CtrlService.inst != null, "Acessibilidade ativa", "Acessibilidade desativada");
        paint(tvOver, Settings.canDrawOverlays(this), "Sobreposição permitida", "Sobreposição bloqueada");

        boolean admin = false;
        try {
            DevicePolicyManager dpm = (DevicePolicyManager) getSystemService(DEVICE_POLICY_SERVICE);
            admin = dpm.isAdminActive(new ComponentName(this, AdminReceiver.class));
        } catch (Exception ignored) {
        }
        paint(tvAdmin, admin, "Bloqueio de tela permitido", "Bloqueio de tela desativado");

        btnConnect.setText(running ? "Reconectar" : "Conectar ao suporte");
        btnStop.setVisibility(running ? View.VISIBLE : View.GONE);
        tvCode.setText(formatCode(Prefs.code(this)));
    }

    private void loadRecordings() {
        if (recList == null) return;
        recList.removeAllViews();
        File dir = new File(getExternalFilesDir(android.os.Environment.DIRECTORY_MOVIES), "SuporteML");
        File[] files = dir.listFiles((d, name) -> name.endsWith(".mp4"));
        if (files == null || files.length == 0) {
            tvNoRecs.setVisibility(View.VISIBLE);
            return;
        }
        tvNoRecs.setVisibility(View.GONE);
        Arrays.sort(files, Comparator.comparingLong(File::lastModified).reversed());
        for (final File f : files) {
            LinearLayout row = new LinearLayout(this);
            row.setOrientation(LinearLayout.HORIZONTAL);
            row.setGravity(Gravity.CENTER_VERTICAL);
            row.setPadding(0, dp(8), 0, dp(8));

            TextView name = new TextView(this);
            name.setText(f.getName().replace(".mp4", "") + "  ·  " + (f.length() / 1024 / 1024) + " MB");
            name.setTextSize(13);
            name.setTextColor(Color.parseColor("#334155"));
            name.setLayoutParams(new LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f));
            row.addView(name);

            TextView share = new TextView(this);
            share.setText("Enviar");
            share.setTextSize(13);
            share.setTypeface(null, android.graphics.Typeface.BOLD);
            share.setTextColor(Color.parseColor("#3483FA"));
            share.setPadding(dp(12), dp(8), dp(4), dp(8));
            share.setOnClickListener(v -> shareFile(f));
            row.addView(share);

            recList.addView(row);
        }
    }

    private int dp(float v) {
        return (int) TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, v, getResources().getDisplayMetrics());
    }

    private void shareFile(File f) {
        Uri u = RecProvider.uriFor(f);
        Intent i = new Intent(Intent.ACTION_SEND);
        i.setType("video/mp4");
        i.putExtra(Intent.EXTRA_STREAM, u);
        i.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
        try {
            startActivity(Intent.createChooser(i, "Enviar gravação"));
        } catch (Exception e) {
            Toast.makeText(this, "Sem app para enviar o vídeo", Toast.LENGTH_SHORT).show();
        }
    }
}
