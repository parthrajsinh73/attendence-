package in.daymark.attendance;

import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.os.Build;
import android.os.Bundle;

import io.flutter.embedding.android.FlutterActivity;

public class MainActivity extends FlutterActivity {
    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            NotificationChannel channel = new NotificationChannel(
                "announcements", "Campus announcements", NotificationManager.IMPORTANCE_DEFAULT);
            channel.setDescription("Updates from your attendance administrator");
            getSystemService(NotificationManager.class).createNotificationChannel(channel);
        }
    }
}
