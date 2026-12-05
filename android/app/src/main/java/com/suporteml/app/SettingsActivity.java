package com.suporteml.app;

import android.app.Activity;
import android.os.Bundle;
import android.view.View;
import android.widget.ArrayAdapter;
import android.widget.Button;
import android.widget.EditText;
import android.widget.Spinner;
import android.widget.Switch;
import android.widget.TextView;
import android.widget.Toast;

public class SettingsActivity extends Activity {

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        setContentView(R.layout.activity_settings);

        final EditText etServer = findViewById(R.id.etServer);
        final Spinner spQuality = findViewById(R.id.spQuality);
        final Switch swMic = findViewById(R.id.swMic);
        final TextView tvCode = findViewById(R.id.tvCodeSettings);
        Button btnSave = findViewById(R.id.btnSave);
        Button btnNewCode = findViewById(R.id.btnNewCode);

        etServer.setText(Prefs.server(this));
        tvCode.setText(Prefs.fullCode(this));

        String[] labels = {"Baixa (480p) — mais leve", "Média (720p) — recomendada", "Alta (1080p) — mais nítida"};
        ArrayAdapter<String> ad = new ArrayAdapter<>(this, android.R.layout.simple_spinner_item, labels);
        ad.setDropDownViewResource(android.R.layout.simple_spinner_dropdown_item);
        spQuality.setAdapter(ad);
        int w = Prefs.width(this);
        spQuality.setSelection(w <= 480 ? 0 : (w <= 720 ? 1 : 2));

        swMic.setChecked(Prefs.mic(this));

        btnSave.setOnClickListener(v -> {
            Prefs.setServer(this, etServer.getText().toString());
            Prefs.setWidth(this, spQuality.getSelectedItemPosition() == 0 ? 480
                    : (spQuality.getSelectedItemPosition() == 1 ? 720 : 1080));
            Prefs.setMic(this, swMic.isChecked());
            Toast.makeText(this, "Configurações salvas", Toast.LENGTH_SHORT).show();
            finish();
        });

        btnNewCode.setOnClickListener(v -> {
            int sfx = 100 + (int) (Math.random() * 900);
            getSharedPreferences("sup", MODE_PRIVATE).edit().putString("suffix", String.valueOf(sfx)).apply();
            tvCode.setText(Prefs.fullCode(this));
            Toast.makeText(this, "Novo código gerado", Toast.LENGTH_SHORT).show();
        });

        findViewById(R.id.btnBack).setOnClickListener(v -> finish());
    }
}
