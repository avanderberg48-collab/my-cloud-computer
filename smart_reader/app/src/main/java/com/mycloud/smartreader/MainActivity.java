package com.mycloud.smartreader;

import android.app.Activity;
import android.os.Bundle;
import android.speech.tts.TextToSpeech;
import android.widget.Button;
import android.widget.TextView;
import java.util.Locale;

public class MainActivity extends Activity implements TextToSpeech.OnInitListener {
    private TextToSpeech tts;
    private TextView statusText;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        setContentView(R.layout.activity_main);

        statusText = (TextView) findViewById(R.id.statusText);
        Button speakButton = (Button) findViewById(R.id.speakButton);

        tts = new TextToSpeech(this, this);

        speakButton.setOnClickListener(v -> {
            if (tts != null) {
                tts.speak("Smart Screen Reader is active and ready.", TextToSpeech.QUEUE_FLUSH, null);
            }
        });
    }

    @Override
    public void onInit(int status) {
        if (status == TextToSpeech.SUCCESS) {
            tts.setLanguage(Locale.US);
            statusText.setText("Ready. Tap speech button to test.");
            tts.speak("Welcome to Smart Screen Reader compatible with Android 5 and 6.", TextToSpeech.QUEUE_FLUSH, null);
        } else {
            statusText.setText("TTS Initialization Failed!");
        }
    }

    @Override
    protected void onDestroy() {
        if (tts != null) {
            tts.stop();
            tts.shutdown();
        }
        super.onDestroy();
    }
}
