package com.suporteml.app;

import android.content.Context;
import android.graphics.Color;

import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.net.URL;

/** Marca configurável via brand.json (site). Guarda em cache local para funcionar offline. */
public final class Brand {

    private static final String DEF_NAME = "Suporte Técnico";
    private static final String DEF_TAG = "Atendimento ao vivo: o atendente acompanha e controla sua tela com segurança.";
    private static final String DEF_SUB = "ATENDIMENTO";
    private static final String DEF_LOGO = "🛟";
    private static final String DEF_ACCENT = "#3483FA";
    private static final String DEF_DARK = "#0B2447";

    private Brand() {}

    private static JSONObject obj(Context c) {
        try {
            return new JSONObject(Prefs.brand(c));
        } catch (Exception e) {
            return new JSONObject();
        }
    }

    public static String name(Context c) {
        return obj(c).optString("name", DEF_NAME);
    }

    public static String tagline(Context c) {
        return obj(c).optString("tagline", DEF_TAG);
    }

    public static String subtitle(Context c) {
        String s = obj(c).optString("subtitle", "");
        return s.isEmpty() ? DEF_SUB : s.toUpperCase();
    }

    public static String logo(Context c) {
        return obj(c).optString("logo", DEF_LOGO);
    }

    public static int accent(Context c) {
        try {
            return Color.parseColor(obj(c).optString("accent", DEF_ACCENT));
        } catch (Exception e) {
            return Color.parseColor(DEF_ACCENT);
        }
    }

    public static int dark(Context c) {
        try {
            return Color.parseColor(obj(c).optString("dark", DEF_DARK));
        } catch (Exception e) {
            return Color.parseColor(DEF_DARK);
        }
    }

    public static void refresh(Context c) {
        final Context app = c.getApplicationContext();
        final String url = Prefs.brandUrl(c);
        if (url.isEmpty()) return;
        new Thread(() -> {
            try {
                HttpURLConnection h = (HttpURLConnection) new URL(url).openConnection();
                h.setConnectTimeout(6000);
                h.setReadTimeout(6000);
                h.setRequestProperty("Cache-Control", "no-cache");
                if (h.getResponseCode() == 200) {
                    InputStream in = h.getInputStream();
                    ByteArrayOutputStream bo = new ByteArrayOutputStream();
                    byte[] buf = new byte[4096];
                    int n;
                    while ((n = in.read(buf)) > 0) bo.write(buf, 0, n);
                    in.close();
                    String json = bo.toString("UTF-8");
                    new JSONObject(json);
                    Prefs.setBrand(app, json);
                }
                h.disconnect();
            } catch (Exception ignored) {
            }
        }).start();
    }
}
