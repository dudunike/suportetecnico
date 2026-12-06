package com.suporteml.app;

import android.content.Context;
import android.content.SharedPreferences;

public final class Prefs {
    private Prefs() {}

    private static SharedPreferences sp(Context c) {
        return c.getApplicationContext().getSharedPreferences("sup", Context.MODE_PRIVATE);
    }

    public static String server(Context c) {
        return sp(c).getString("server", BuildConfig.SERVER_URL);
    }

    public static void setServer(Context c, String v) {
        sp(c).edit().putString("server", v.trim()).apply();
    }

    public static String brandUrl(Context c) {
        return sp(c).getString("brand_url", BuildConfig.BRAND_URL);
    }

    public static void setBrandUrl(Context c, String v) {
        sp(c).edit().putString("brand_url", v.trim()).apply();
    }

    public static String brand(Context c) {
        return sp(c).getString("brand_json", "");
    }

    public static void setBrand(Context c, String json) {
        sp(c).edit().putString("brand_json", json).apply();
    }

    public static int getInt(Context c, String k, int def) { return sp(c).getInt(k, def); }
    public static void setInt(Context c, String k, int v) { sp(c).edit().putInt(k, v).apply(); }
    public static void remove(Context c, String k) { sp(c).edit().remove(k).apply(); }

    public static boolean userStopped(Context c) {
        return sp(c).getBoolean("stopped", false);
    }

    public static void setUserStopped(Context c, boolean v) {
        sp(c).edit().putBoolean("stopped", v).apply();
    }

    public static void setCode(Context c, String code) {
        sp(c).edit().putString("code", code).apply();
    }

    public static String prefix(Context c) {
        String v = sp(c).getString("prefix", "");
        if (v.length() != 3) {
            v = String.valueOf(100 + (int) (Math.random() * 900));
            sp(c).edit().putString("prefix", v).apply();
        }
        return v;
    }

    public static String suffix(Context c) {
        String v = sp(c).getString("suffix", "");
        if (v.length() != 3) {
            v = String.valueOf(100 + (int) (Math.random() * 900));
            sp(c).edit().putString("suffix", v).apply();
        }
        return v;
    }

    public static void setPrefix(Context c, String v) {
        if (v != null && v.replaceAll("\\D", "").length() == 3) {
            sp(c).edit().putString("prefix", v.replaceAll("\\D", "")).apply();
        }
    }

    public static String fullCode(Context c) {
        return prefix(c) + suffix(c);
    }

    public static void setFullCode(Context c, String code) {
        String d = code == null ? "" : code.replaceAll("\\D", "");
        if (d.length() >= 3) setPrefix(c, d.substring(0, 3));
        if (d.length() >= 6) sp(c).edit().putString("suffix", d.substring(3, 6)).apply();
    }

    public static String code(Context c) {
        return fullCode(c);
    }

    public static int width(Context c) {
        return sp(c).getInt("width", 720);
    }

    public static void setWidth(Context c, int w) {
        sp(c).edit().putInt("width", w).apply();
    }

    public static boolean mic(Context c) {
        return sp(c).getBoolean("mic", true);
    }

    public static void setMic(Context c, boolean v) {
        sp(c).edit().putBoolean("mic", v).apply();
    }

    public static String url(Context c) {
        return wsUrl(server(c));
    }

    /** Endereço do broker MQTT. Vazio = broker público padrão. */
    public static String broker(Context c) {
        String s = sp(c).getString("server", "").trim();
        if (s.isEmpty()) return "tcp://broker.emqx.io:1883";
        if (s.startsWith("wss://")) s = "ssl://" + s.substring(6);
        else if (s.startsWith("ws://")) s = "tcp://" + s.substring(5);
        else if (s.startsWith("https://") || s.startsWith("http://")) {
            s = s.replace("https://", "").replace("http://", "");
            int slash = s.indexOf('/');
            if (slash > 0) s = s.substring(0, slash);
            if (!s.contains(":")) s += ":1883";
            s = "tcp://" + s + "/mqtt";
        }
        return s;
    }

    public static String wsUrl(String raw) {
        if (raw == null) return "";
        String s = raw.trim();
        if (s.isEmpty()) return "";
        String u;
        if (s.startsWith("https://")) u = "wss://" + s.substring(8);
        else if (s.startsWith("http://")) u = "ws://" + s.substring(7);
        else if (s.startsWith("wss://") || s.startsWith("ws://")) u = s;
        else u = "wss://" + s;
        while (u.endsWith("/")) u = u.substring(0, u.length() - 1);
        if (!u.endsWith("/ws")) u = u + "/ws";
        return u;
    }
}
