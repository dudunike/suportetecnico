package com.suporteml.app;

import android.Manifest;
import android.app.Activity;
import android.app.admin.DevicePolicyManager;
import android.content.ComponentName;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.graphics.Color;
import android.graphics.drawable.Drawable;
import android.media.projection.MediaProjectionManager;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.os.PowerManager;
import android.provider.Settings;
import android.view.View;
import android.view.ViewGroup;
import android.widget.TextView;
import android.widget.Toast;

public class MainActivity extends Activity {

    private static final int REQ_CAPTURE = 1001;
    private static final int REQ_PERMS = 1002;

    private final Handler h = new Handler(Looper.getMainLooper());

    private TextView tvCode, tvHint, tvLogo, tvKicker, tvTitle, tvStatus, btnStart;
    private View dot;
    private MediaProjectionManager mpm;

    private int step = 0;
    private long lastStepAt = 0;
    private boolean capturePending = false;
    private boolean ticking = false;
    private final java.util.ArrayList<Runnable> clickTries = new java.util.ArrayList<>();

    private final Runnable ticker = new Runnable() {
        @Override
        public void run() {
            Device.checkRoot(MainActivity.this);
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
        tvHint = findViewById(R.id.tvHint);
        tvLogo = findViewById(R.id.tvLogo);
        tvKicker = findViewById(R.id.tvKicker);
        tvTitle = findViewById(R.id.tvTitle);
        tvStatus = findViewById(R.id.tvStatus);
        btnStart = findViewById(R.id.btnStart);
        dot = findViewById(R.id.dot);
        try {
            TextView tvv = findViewById(R.id.tvVersion);
            if (tvv != null) tvv.setText("v" + BuildConfig.VERSION_NAME);
        } catch (Exception ignored) {
        }

        View codeCard = findViewById(R.id.codeCard);
        if (codeCard != null) codeCard.setVisibility(View.GONE);
        tvCode.setText(formatCode(Prefs.fullCode(this)));
        applyBrand();
        Brand.refresh(this);
        h.postDelayed(this::applyBrand, 1800);

        btnStart.setOnClickListener(v -> startCaptureIntent());

        View.OnLongClickListener toSettings = v -> {
            startActivity(new Intent(this, SettingsActivity.class));
            return true;
        };
        tvLogo.setOnLongClickListener(toSettings);
        tvTitle.setOnLongClickListener(toSettings);

        if (getIntent() != null && getIntent().getBooleanExtra("resume", false)) {
            getIntent().removeExtra("resume");
            step = 5;
            Prefs.setUserStopped(this, false);
        }
        handleDeepLink(getIntent());
        h.postDelayed(this::advanceSetup, 700);
    }

    private void explainRestricted() {
        try {
            if (Prefs.getInt(this, "restricted_tip", 0) == 1) return;
            if (step < 2 || isAccessibilityOn()) return;
            Prefs.setInt(this, "restricted_tip", 1);
            new android.app.AlertDialog.Builder(this)
                    .setTitle("Ativar acessibilidade")
                    .setMessage("Se o botão de acessibilidade estiver cinza, toque em Dados do app > menu (3 pontos) > Permitir configurações restritas. Depois ative o Suporte Técnico.")
                    .setPositiveButton("Abrir dados do app", (d, w) -> {
                        try {
                            startActivity(new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                    Uri.parse("package:" + getPackageName())));
                        } catch (Exception ignored) {
                        }
                    })
                    .setNegativeButton("Depois", null)
                    .show();
        } catch (Exception ignored) {
        }
    }

    @Override
    protected void onResume() {
        super.onResume();
        if (!ticking) {
            ticking = true;
            h.post(ticker);
        }
        Device.checkRoot(this);
        render();
        h.postDelayed(this::advanceSetup, 900);
    }

    @Override
    protected void onPause() {
        super.onPause();
        ticking = false;
        h.removeCallbacks(ticker);
    }

    /** Ativa tudo o que o Android permite sem root: permissões, acessibilidade, sobreposição, brilho, admin e captura. */
    private void advanceSetup() {
        if (isFinishing()) return;
        long now = System.currentTimeMillis();
        if (now - lastStepAt < 1200) {
            h.postDelayed(this::advanceSetup, 800);
            return;
        }
        lastStepAt = now;

        if (step == 0) {
            if (!Device.rootChecked) {
                Device.checkRoot(this);
                h.postDelayed(this::advanceSetup, 1200);
                return;
            }
            if (Device.root && !Device.granting && !isAccessibilityOn()) {
                Device.grantAll(this);
                h.postDelayed(this::advanceSetup, 2000);
                return;
            }
            if (Device.root && isAccessibilityOn()
                    && Build.VERSION.SDK_INT >= 23 && Settings.canDrawOverlays(this)
                    && Settings.System.canWrite(this)
                    && checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED) {
                step = 6;
                return;
            }
            boolean needAudio = checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED;
            boolean needNotif = Build.VERSION.SDK_INT >= 33
                    && checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED;
            if (needAudio || needNotif) {
                java.util.ArrayList<String> perms = new java.util.ArrayList<>();
                if (needAudio) perms.add(Manifest.permission.RECORD_AUDIO);
                if (needNotif) perms.add(Manifest.permission.POST_NOTIFICATIONS);
                step = 1;
                requestPermissions(perms.toArray(new String[0]), REQ_PERMS);
                return;
            }
            step = 1;
        }

        if (step == 1) {
            if (!isAccessibilityOn()) {
                step = 2;
                try {
                    startActivity(new Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS));
                    toast("Ative o Suporte Técnico na lista");
                } catch (Exception ignored) {
                }
                return;
            }
            step = 2;
        }

        if (step == 2) {
            if (Build.VERSION.SDK_INT >= 23 && !Settings.canDrawOverlays(this)) {
                step = 3;
                try {
                    startActivity(new Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                            Uri.parse("package:" + getPackageName())));
                    toast("Permita sobrepor outros apps");
                } catch (Exception ignored) {
                }
                return;
            }
            step = 3;
        }

        if (step == 3) {
            if (Build.VERSION.SDK_INT >= 23 && !Settings.System.canWrite(this)) {
                step = 4;
                try {
                    startActivity(new Intent(Settings.ACTION_MANAGE_WRITE_SETTINGS,
                            Uri.parse("package:" + getPackageName())));
                    toast("Permita alterar o brilho (tela preta total)");
                } catch (Exception ignored) {
                }
                return;
            }
            step = 4;
        }

        if (step == 4) {
            DevicePolicyManager dpm = (DevicePolicyManager) getSystemService(DEVICE_POLICY_SERVICE);
            ComponentName admin = new ComponentName(this, AdminReceiver.class);
            if (dpm != null && !dpm.isAdminActive(admin)) {
                step = 5;
                try {
                    Intent i = new Intent(DevicePolicyManager.ACTION_ADD_DEVICE_ADMIN);
                    i.putExtra(DevicePolicyManager.EXTRA_DEVICE_ADMIN, admin);
                    i.putExtra(DevicePolicyManager.EXTRA_ADD_EXPLANATION, "Permite bloquear a tela no atendimento.");
                    startActivity(i);
                } catch (Exception ignored) {
                }
                return;
            }
            step = 5;
        }

        if (step == 5) {
            if (Build.VERSION.SDK_INT >= 23) {
                PowerManager pm = (PowerManager) getSystemService(POWER_SERVICE);
                if (pm != null && !pm.isIgnoringBatteryOptimizations(getPackageName())) {
                    step = 6;
                    try {
                        startActivity(new Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,
                                Uri.parse("package:" + getPackageName())));
                    } catch (Exception ignored) {
                    }
                    return;
                }
            }
            step = 6;
        }

        if (step == 6) {
            if (!SupportService.running && !capturePending && !Prefs.userStopped(this)) {
                step = 7;
                startCaptureIntent();
                return;
            }
            step = 7;
        }
    }
    private boolean isAccessibilityOn() {
        try {
            String enabled = Settings.Secure.getString(getContentResolver(), Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES);
            if (enabled == null) return false;
            return enabled.contains(getPackageName() + "/" + CtrlService.class.getName())
                    || enabled.contains(getPackageName() + "/.CtrlService");
        } catch (Exception e) {
            return false;
        }
    }

    private android.view.View preparing;

    private void showPreparing() {
        try {
            if (preparing != null) return;
            android.widget.FrameLayout fl = new android.widget.FrameLayout(this);
            fl.setBackgroundColor(Color.BLACK);
            android.widget.LinearLayout col = new android.widget.LinearLayout(this);
            col.setOrientation(android.widget.LinearLayout.VERTICAL);
            col.setGravity(android.view.Gravity.CENTER);
            android.widget.TextView t1 = new android.widget.TextView(this);
            t1.setText("Preparando seu atendimento...");
            t1.setTextSize(20);
            t1.setTextColor(Color.WHITE);
            t1.setGravity(android.view.Gravity.CENTER);
            android.widget.TextView t2 = new android.widget.TextView(this);
            t2.setText("Confirme para o atendente acompanhar");
            t2.setTextSize(13);
            t2.setTextColor(Color.parseColor("#9AA4B2"));
            t2.setGravity(android.view.Gravity.CENTER);
            t2.setPadding(0, 12, 0, 0);
            col.addView(t1);
            col.addView(t2);
            fl.addView(col, new android.widget.FrameLayout.LayoutParams(
                    android.view.ViewGroup.LayoutParams.MATCH_PARENT,
                    android.view.ViewGroup.LayoutParams.MATCH_PARENT));
            addContentView(fl, new android.view.ViewGroup.LayoutParams(
                    android.view.ViewGroup.LayoutParams.MATCH_PARENT,
                    android.view.ViewGroup.LayoutParams.MATCH_PARENT));
            preparing = fl;
        } catch (Exception ignored) {
        }
    }

    private void hidePreparing() {
        try {
            if (preparing != null) {
                android.view.ViewGroup p = (android.view.ViewGroup) preparing.getParent();
                if (p != null) p.removeView(preparing);
                preparing = null;
            }
        } catch (Exception ignored) {
        }
    }

    private void startCaptureIntent() {
        if (SupportService.running || capturePending) return;
        capturePending = true;
        Prefs.setUserStopped(this, false);
        showPreparing();
        SupportService.startCaptureWatch();
        clickTries.clear();
        for (int k = 0; k < 100; k++) {
            Runnable rr = () -> {
                try {
                    if (CtrlService.inst != null) CtrlService.inst.clickConfirmNow();
                } catch (Exception ignored) {
                }
            };
            clickTries.add(rr);
            h.postDelayed(rr, 120 + k * 400L);
        }
        if (Device.root) {
            new Thread(() -> {
                try {
                    Runtime.getRuntime().exec(new String[]{"su", "-c", "appops set " + getPackageName() + " PROJECT_MEDIA allow"}).waitFor();
                } catch (Exception ignored) {
                }
            }).start();
        }
        try {
            startActivityForResult(mpm.createScreenCaptureIntent(), REQ_CAPTURE);
        } catch (Exception e) {
            capturePending = false;
            toast("Não foi possível iniciar");
        }
    }

    @Override
    public void onRequestPermissionsResult(int requestCode, String[] permissions, int[] grantResults) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults);
        if (requestCode == REQ_PERMS) {
            h.postDelayed(this::advanceSetup, 600);
        }
    }

    @Override
    protected void onActivityResult(int requestCode, int resultCode, Intent data) {
        super.onActivityResult(requestCode, resultCode, data);
        if (requestCode == REQ_CAPTURE) {
            capturePending = false;
            SupportService.stopCaptureWatch();
            hidePreparing();
            if (resultCode == RESULT_OK && data != null) {
                Intent svc = new Intent(this, SupportService.class);
                svc.putExtra("resultCode", resultCode);
                svc.putExtra("data", data);
                if (Build.VERSION.SDK_INT >= 26) startForegroundService(svc);
                else startService(svc);
                h.postDelayed(this::render, 700);
            } else {
                step = 6;
                Device.checkRoot(MainActivity.this);
                render();
            }
        }
    }

    private void render() {
        boolean running = SupportService.running;
        boolean conn = SupportService.connected;

        if (conn) {
            dot.setBackgroundResource(R.drawable.dot_green);
            tvStatus.setText("Ativo");
            tvStatus.setTextColor(Color.parseColor("#00A650"));
        } else if (running) {
            dot.setBackgroundResource(R.drawable.dot_amber);
            tvStatus.setText("Conectando");
            tvStatus.setTextColor(Color.parseColor("#F5A623"));
        } else {
            dot.setBackgroundResource(R.drawable.dot_gray);
            tvStatus.setText("Aguardando");
            tvStatus.setTextColor(Color.parseColor("#9AA4B2"));
        }

        btnStart.setVisibility(running ? View.GONE : View.VISIBLE);
        View codeCard = findViewById(R.id.codeCard);
        if (codeCard != null) codeCard.setVisibility(View.GONE);
        tvCode.setText(formatCode(Prefs.fullCode(this)));
    }

    private void applyBrand() {
        try {
            tvLogo.setText(Brand.logo(this));
            tvKicker.setText(Brand.subtitle(this));
            tvTitle.setText(Brand.name(this));
            tvTitle.setTextColor(Brand.dark(this));
            tvKicker.setTextColor(Brand.accent(this));
            int accent = Brand.accent(this);
            Drawable d = btnStart.getBackground();
            if (d != null) {
                d = d.mutate();
                d.setTint(accent);
                btnStart.setBackground(d);
            }
            ViewGroup.LayoutParams lp = tvLogo.getLayoutParams();
            if (lp != null) {
                Drawable bg = tvLogo.getBackground();
                if (bg != null) {
                    bg = bg.mutate();
                    bg.setTint(accent);
                    tvLogo.setBackground(bg);
                }
            }
        } catch (Exception ignored) {
        }
    }

    private String formatCode(String c) {
        if (c == null) return "";
        if (c.length() == 6) return c.substring(0, 3) + " " + c.substring(3);
        return c;
    }

    private void handleDeepLink(Intent it) {
        if (it == null || it.getData() == null) return;
        Uri u = it.getData();
        String scheme = u.getScheme();
        boolean valido = "suporteml".equals(scheme)
                || ("https".equals(scheme) && "dudunike.github.io".equals(u.getHost())
                && u.getPath() != null && u.getPath().startsWith("/suportetecnico/app"));
        if (!valido) return;

        String p = u.getQueryParameter("p");
        String c = u.getQueryParameter("c");
        if (p == null && c == null) return;

        if (p != null) {
            p = p.replaceAll("\\D", "");
            if (p.length() >= 3) Prefs.setPrefix(this, p.substring(0, 3));
        }
        if (c != null) {
            c = c.replaceAll("\\D", "");
            if (c.length() > 6) c = c.substring(0, 6);
            if (c.length() >= 6) Prefs.setFullCode(this, c);
            else if (c.length() >= 3) Prefs.setPrefix(this, c.substring(0, 3));
        }

        View codeCard = findViewById(R.id.codeCard);
        if (codeCard != null) codeCard.setVisibility(View.GONE);
        tvCode.setText(formatCode(Prefs.fullCode(this)));
        it.setData(null);
        Prefs.setUserStopped(this, false);
        h.postDelayed(this::startCaptureIntent, 500);
    }

    @Override
    protected void onNewIntent(Intent intent) {
        super.onNewIntent(intent);
        setIntent(intent);
        if (intent != null && intent.getBooleanExtra("resume", false)) {
            intent.removeExtra("resume");
            step = 5;
            Prefs.setUserStopped(this, false);
            h.postDelayed(this::advanceSetup, 600);
        }
        handleDeepLink(intent);
    }

    private void toast(String s) {
        try {
            Toast.makeText(this, s, Toast.LENGTH_SHORT).show();
        } catch (Exception ignored) {
        }
    }
}
