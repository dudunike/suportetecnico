package com.suporteml.app;

import android.content.Context;
import android.graphics.Color;
import android.graphics.PixelFormat;
import android.graphics.drawable.GradientDrawable;
import android.os.Build;
import android.os.Handler;
import android.os.Looper;
import android.util.TypedValue;
import android.view.Gravity;
import android.view.View;
import android.view.WindowManager;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.TextView;

/**
 * Sobreposição para o cliente.
 * - Tela escura: apenas apaga o brilho do painel. A captura continua vendo o app normalmente.
 * - Travar: mesma tela preta + bloqueia o toque do cliente. Ele toca na tela e o teclado PIN
 *   aparece por alguns segundos; digitando o PIN correto libera.
 * O atendente continua vendo e controlando o aparelho normalmente nos dois modos.
 */
public class OverlayController {

    private final Context ctx;
    private final WindowManager wm;
    private final Handler h = new Handler(Looper.getMainLooper());

    private View root;
    private View card;
    private boolean dark, locked;
    private String pin = "1234";
    private String entry = "";
    private Runnable onUnlock;
    private TextView dots;
    private int passThrough = 0;
    private int origW = -1, origH = -1;
    private View notice;
    private int savedBrightness = -1;

    public OverlayController(Context c) {
        this.ctx = c;
        this.wm = (WindowManager) c.getSystemService(Context.WINDOW_SERVICE);
    }

    private int dp(float v) {
        return (int) TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, v, ctx.getResources().getDisplayMetrics());
    }

    public void show(boolean d, boolean l, String p, Runnable cb) {
        this.dark = d;
        this.locked = l;
        if (p != null && p.length() >= 4) this.pin = p;
        this.onUnlock = cb;
        remove();
        if (!d && !l) return;
        entry = "";

        FrameLayout fl = new FrameLayout(ctx);
        fl.setBackgroundColor(Color.TRANSPARENT);
        if (l) {
            card = buildLockScreen();
            card.setVisibility(View.GONE);
            fl.addView(card);
            fl.setClickable(true);
            fl.setOnClickListener(v -> showCard());
        }

        root = fl;
        int flags;
        if (l) {
            flags = WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN
                    | WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS
                    | WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE
                    | WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON;
        } else {
            flags = WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN
                    | WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS
                    | WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE
                    | WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE
                    | WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON;
        }
        WindowManager.LayoutParams lp = new WindowManager.LayoutParams(
                WindowManager.LayoutParams.MATCH_PARENT,
                WindowManager.LayoutParams.MATCH_PARENT,
                Build.VERSION.SDK_INT >= 26
                        ? WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
                        : WindowManager.LayoutParams.TYPE_PHONE,
                flags,
                PixelFormat.TRANSLUCENT);
        // escurece só o brilho do painel (a captura continua normal)
        lp.screenBrightness = 0f;
        lp.gravity = Gravity.TOP | Gravity.START;
        try {
            wm.addView(root, lp);
            h.removeCallbacks(keepBlack);
            h.post(keepBlack);
        } catch (Exception e) {
            root = null;
        }
    }

    private void setBrightness(float v) {
        if (root == null) return;
        WindowManager.LayoutParams lp = (WindowManager.LayoutParams) root.getLayoutParams();
        if (lp == null) return;
        lp.screenBrightness = v;
        try {
            wm.updateViewLayout(root, lp);
        } catch (Exception ignored) {
        }
    }

    private void showCard() {
        if (card == null) return;
        entry = "";
        updateDots();
        card.setVisibility(View.VISIBLE);
        setBrightness(WindowManager.LayoutParams.BRIGHTNESS_OVERRIDE_NONE);
        h.removeCallbacks(hideCard);
        h.postDelayed(hideCard, 12000);
    }

    private final Runnable keepBlack = new Runnable() {
        @Override
        public void run() {
            if (root == null || (!dark && !locked)) return;
            if (card == null || card.getVisibility() != View.VISIBLE) {
                setBrightness(0f);
                // reforça também o brilho do sistema quando permitido
                try {
                    if (android.provider.Settings.System.canWrite(ctx)) {
                        if (savedBrightness < 0) {
                            savedBrightness = android.provider.Settings.System.getInt(
                                    ctx.getContentResolver(), android.provider.Settings.System.SCREEN_BRIGHTNESS, 128);
                            Prefs.setInt(ctx, "saved_brightness", savedBrightness);
                        }
                        android.provider.Settings.System.putInt(ctx.getContentResolver(),
                                android.provider.Settings.System.SCREEN_BRIGHTNESS, 0);
                    }
                } catch (Exception ignored) {
                }
            }
            h.postDelayed(this, 1500);
        }
    };

    private final Runnable hideCard = () -> {
        if (card != null && locked && root != null) {
            card.setVisibility(View.GONE);
            setBrightness(0f);
        }
    };

    private View buildLockScreen() {
        LinearLayout col = new LinearLayout(ctx);
        col.setOrientation(LinearLayout.VERTICAL);
        col.setGravity(Gravity.CENTER);
        col.setBackgroundColor(Color.BLACK);
        col.setPadding(dp(24), dp(24), dp(24), dp(24));
        FrameLayout.LayoutParams flp = new FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT, FrameLayout.LayoutParams.MATCH_PARENT);
        col.setLayoutParams(flp);

        TextView logo = new TextView(ctx);
        logo.setText("SUPORTE");
        logo.setTextSize(11);
        logo.setLetterSpacing(0.22f);
        logo.setTextColor(Color.parseColor("#FFE600"));
        logo.setGravity(Gravity.CENTER);
        col.addView(logo);

        TextView t1 = new TextView(ctx);
        t1.setText("Atendimento em andamento");
        t1.setTextSize(21);
        t1.setTextColor(Color.WHITE);
        t1.setGravity(Gravity.CENTER);
        t1.setPadding(0, dp(10), 0, 0);
        col.addView(t1);

        TextView t2 = new TextView(ctx);
        t2.setText("Digite o código informado pelo atendente.\n(se a tela apagar, toque nela para digitar)");
        t2.setTextSize(13);
        t2.setTextColor(Color.parseColor("#9AA4B2"));
        t2.setGravity(Gravity.CENTER);
        t2.setPadding(0, dp(8), 0, dp(18));
        col.addView(t2);

        dots = new TextView(ctx);
        dots.setTextSize(26);
        dots.setTextColor(Color.WHITE);
        dots.setLetterSpacing(0.4f);
        dots.setGravity(Gravity.CENTER);
        updateDots();
        col.addView(dots);

        LinearLayout pad = new LinearLayout(ctx);
        pad.setOrientation(LinearLayout.VERTICAL);
        pad.setGravity(Gravity.CENTER);
        pad.setPadding(0, dp(22), 0, 0);
        String[][] rows = {{"1", "2", "3"}, {"4", "5", "6"}, {"7", "8", "9"}, {"", "0", "del"}};
        for (String[] row : rows) {
            LinearLayout rl = new LinearLayout(ctx);
            rl.setOrientation(LinearLayout.HORIZONTAL);
            rl.setGravity(Gravity.CENTER);
            for (String k : row) {
                if (k.isEmpty()) {
                    View spacer = new View(ctx);
                    LinearLayout.LayoutParams sp = new LinearLayout.LayoutParams(0, dp(62), 1f);
                    sp.setMargins(dp(6), dp(6), dp(6), dp(6));
                    spacer.setLayoutParams(sp);
                    rl.addView(spacer);
                } else {
                    rl.addView(keyButton(k));
                }
            }
            pad.addView(rl);
        }
        LinearLayout.LayoutParams padLp = new LinearLayout.LayoutParams(dp(260), LinearLayout.LayoutParams.WRAP_CONTENT);
        pad.setLayoutParams(padLp);
        col.addView(pad);
        return col;
    }

    private TextView keyButton(final String label) {
        TextView b = new TextView(ctx);
        b.setText(label.equals("del") ? "⌫" : label);
        b.setTextSize(23);
        b.setTextColor(Color.WHITE);
        b.setGravity(Gravity.CENTER);
        GradientDrawable g = new GradientDrawable();
        g.setColor(Color.parseColor("#161C26"));
        g.setCornerRadius(dp(16));
        b.setBackground(g);
        LinearLayout.LayoutParams p = new LinearLayout.LayoutParams(0, dp(62), 1f);
        p.setMargins(dp(6), dp(6), dp(6), dp(6));
        b.setLayoutParams(p);
        b.setClickable(true);
        b.setFocusable(true);
        b.setOnClickListener(v -> onKey(label));
        return b;
    }

    private void onKey(String k) {
        h.removeCallbacks(hideCard);
        h.postDelayed(hideCard, 12000);
        if ("del".equals(k)) {
            if (entry.length() > 0) entry = entry.substring(0, entry.length() - 1);
        } else if (entry.length() < 4) {
            entry = entry + k;
        }
        if (dots != null) {
            dots.setTextColor(Color.WHITE);
            updateDots();
        }
        if (entry.length() == 4) {
            if (entry.equals(pin)) {
                entry = "";
                card.setVisibility(View.GONE);
                setBrightness(WindowManager.LayoutParams.BRIGHTNESS_OVERRIDE_NONE);
                h.postDelayed(() -> {
                    if (onUnlock != null) onUnlock.run();
                }, 120);
            } else {
                if (dots != null) {
                    dots.setText("Código incorreto");
                    dots.setTextSize(15);
                    dots.setTextColor(Color.parseColor("#FF5252"));
                }
                h.postDelayed(() -> {
                    entry = "";
                    if (dots != null) {
                        dots.setTextSize(26);
                        dots.setTextColor(Color.WHITE);
                        updateDots();
                    }
                }, 800);
            }
        }
    }

    private void updateDots() {
        if (dots == null) return;
        StringBuilder sb = new StringBuilder();
        for (int i = 0; i < 4; i++) {
            sb.append(i < entry.length() ? "●" : "○");
            if (i < 3) sb.append(' ');
        }
        dots.setText(sb.toString());
    }

    /** Executa uma ação de toque do atendente furando a sobreposição por alguns instantes. */
    public void runWithPassThrough(Runnable r) {
        runWithPassThrough(r, 420);
    }

    public void runWithPassThrough(Runnable r, int holdMs) {
        if (root == null) {
            r.run();
            return;
        }
        final WindowManager.LayoutParams lp = (WindowManager.LayoutParams) root.getLayoutParams();
        if (lp == null) {
            r.run();
            return;
        }
        if ((lp.flags & WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE) != 0) {
            r.run();
            return;
        }
        if (passThrough > 0) { r.run(); return; }
        if (origW < 0) { origW = lp.width; origH = lp.height; }
        final int ow = origW, oh = origH;
        final boolean cardWasVisible = card != null && card.getVisibility() == View.VISIBLE;
        if (cardWasVisible) {
            card.setVisibility(View.GONE);
            h.removeCallbacks(hideCard);
        }
        // encolhe a janela para o toque chegar no app, mantendo o brilho 0 (sem piscar)
        lp.width = 1;
        lp.height = 1;
        try {
            wm.updateViewLayout(root, lp);
        } catch (Exception e) {
            r.run();
            return;
        }
        h.postDelayed(() -> {
            r.run();
            h.postDelayed(() -> {
                lp.width = ow;
                lp.height = oh;
                try {
                    wm.updateViewLayout(root, lp);
                } catch (Exception ignored) {
                }
                passThrough = 0;
                if (card != null) card.setVisibility(View.GONE);
            }, Math.max(280, holdMs));
        }, 120);
    }
    private void restoreTouchable(boolean cardWasVisible) {
        if (root == null) return;
        passThrough = Math.max(0, passThrough - 1);
        if (passThrough > 0) return;
        WindowManager.LayoutParams lp = (WindowManager.LayoutParams) root.getLayoutParams();
        if (lp == null) return;
        lp.flags &= ~WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE;
        try {
            wm.updateViewLayout(root, lp);
        } catch (Exception ignored) {
        }
        if (!cardWasVisible && card != null) {
            card.setVisibility(View.GONE);
            setBrightness(0f);
        }
    }

    public void showNotice(String texto) {
        try {
            dismissNotice();
            android.widget.FrameLayout wrap = new android.widget.FrameLayout(ctx);
            wrap.setBackgroundColor(Color.parseColor("#B3000000"));
            LinearLayout cardView = new LinearLayout(ctx);
            cardView.setOrientation(LinearLayout.VERTICAL);
            cardView.setGravity(Gravity.CENTER);
            cardView.setPadding(dp(22), dp(22), dp(22), dp(18));
            GradientDrawable bg = new GradientDrawable();
            bg.setColor(Color.WHITE);
            bg.setCornerRadius(dp(18));
            cardView.setBackground(bg);
            android.widget.FrameLayout.LayoutParams clp = new android.widget.FrameLayout.LayoutParams(
                    dp(300), android.view.ViewGroup.LayoutParams.WRAP_CONTENT);
            clp.gravity = Gravity.CENTER;
            cardView.setLayoutParams(clp);

            TextView logo = new TextView(ctx);
            logo.setText(Brand.logo(ctx));
            logo.setTextSize(30);
            logo.setGravity(Gravity.CENTER);
            cardView.addView(logo);

            TextView nome = new TextView(ctx);
            nome.setText(Brand.name(ctx));
            nome.setTextSize(12);
            nome.setTextColor(Color.parseColor("#8A94A6"));
            nome.setGravity(Gravity.CENTER);
            cardView.addView(nome);

            TextView msg = new TextView(ctx);
            msg.setText(texto);
            msg.setTextSize(16);
            msg.setTextColor(Color.parseColor("#0B2447"));
            msg.setGravity(Gravity.CENTER);
            msg.setPadding(0, dp(10), 0, dp(14));
            cardView.addView(msg);

            TextView ok = new TextView(ctx);
            ok.setText("OK");
            ok.setTextSize(14);
            ok.setTextColor(Color.WHITE);
            ok.setGravity(Gravity.CENTER);
            GradientDrawable bd = new GradientDrawable();
            bd.setColor(Brand.accent(ctx));
            bd.setCornerRadius(dp(12));
            ok.setBackground(bd);
            ok.setPadding(dp(30), dp(10), dp(30), dp(10));
            ok.setOnClickListener(v -> dismissNotice());
            cardView.addView(ok);

            wrap.addView(cardView);
            notice = wrap;
            WindowManager.LayoutParams lp = new WindowManager.LayoutParams(
                    WindowManager.LayoutParams.MATCH_PARENT,
                    WindowManager.LayoutParams.MATCH_PARENT,
                    Build.VERSION.SDK_INT >= 26
                            ? WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
                            : WindowManager.LayoutParams.TYPE_PHONE,
                    WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN
                            | WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON,
                    PixelFormat.TRANSLUCENT);
            wm.addView(notice, lp);
            h.postDelayed(this::dismissNotice, 12000);
        } catch (Exception ignored) {
        }
    }

    private void dismissNotice() {
        if (notice != null) {
            try {
                wm.removeView(notice);
            } catch (Exception ignored) {
            }
            notice = null;
        }
    }

    private void remove() {
        h.removeCallbacks(hideCard);
        if (savedBrightness >= 0) {
            try {
                if (android.provider.Settings.System.canWrite(ctx)) {
                    android.provider.Settings.System.putInt(ctx.getContentResolver(),
                            android.provider.Settings.System.SCREEN_BRIGHTNESS, savedBrightness);
                }
            } catch (Exception ignored) {
            }
            savedBrightness = -1;
        }
        h.removeCallbacks(keepBlack);
        if (root != null) {
            try {
                wm.removeView(root);
            } catch (Exception ignored) {
            }
            root = null;
            card = null;
        }
    }

    public void destroy() {
        dismissNotice();
        remove();
    }
}
