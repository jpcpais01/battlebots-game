package com.godot.game;

import android.content.Context;
import android.content.Intent;
import android.content.pm.*;
import android.provider.Settings;
import java.io.*;
import org.junit.Test;
import org.junit.runner.RunWith;
import org.robolectric.RobolectricTestRunner;
import org.robolectric.RuntimeEnvironment;
import org.robolectric.annotation.Config;
import static org.junit.Assert.*;
import static org.robolectric.Shadows.shadowOf;

@RunWith(RobolectricTestRunner.class)
@Config(sdk = 34)
public class UpdateTest {
    private final Context app = RuntimeEnvironment.getApplication();

    private PackageInfo info(int code, int key) {
        PackageInfo info = new PackageInfo();
        info.packageName = app.getPackageName();
        info.versionName = "1.2.0";
        info.setLongVersionCode(code);
        info.signingInfo = new SigningInfo();
        shadowOf(info.signingInfo).setSignatures(new Signature[]{new Signature(new byte[]{(byte)key})});
        return info;
    }

    @Test public void onlySamePackageNewerCodeSameSigner() {
        File file = new File(app.getCacheDir(), "partial.apk");
        PackageManager pm = app.getPackageManager();
        PackageInfo installed = info(71, 1);
        PackageInfo other = info(72, 1);
        other.packageName = "other.app";
        for (PackageInfo invalid : new PackageInfo[]{other, info(71, 1), info(70, 1), info(72, 2)}) {
            shadowOf(pm).setPackageArchiveInfo(file.getPath(), invalid);
            assertThrows(SecurityException.class, () -> GameUpdates.verify(pm, installed, file, "1.2.0"));
        }
        shadowOf(pm).setPackageArchiveInfo(file.getPath(), info(72, 1));
        assertThrows(SecurityException.class, () -> GameUpdates.verify(pm, installed, file, "2.0.0"));
        GameUpdates.verify(pm, installed, file, "1.2.0");
    }

    @Test public void installerReceivesOnlyPrivateUpdateWithReadAccess() throws Exception {
        File file = new File(app.getCacheDir(), "updates/BattleBots.apk");
        file.getParentFile().mkdirs();
        try (FileOutputStream stream = new FileOutputStream(file)) {
            stream.write(42);
        }
        shadowOf(app.getPackageManager()).setCanRequestPackageInstalls(false);
        Intent settings = GameUpdates.installerIntent(app, file);
        assertEquals(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, settings.getAction());
        assertEquals("package:games.battlebots.pit", settings.getDataString());
        shadowOf(app.getPackageManager()).setCanRequestPackageInstalls(true);
        Intent intent = GameUpdates.installerIntent(app, file);
        assertEquals(Intent.ACTION_VIEW, intent.getAction());
        assertEquals(Intent.FLAG_GRANT_READ_URI_PERMISSION, intent.getFlags());
        assertEquals("application/vnd.android.package-archive", intent.getType());
        assertEquals("content://games.battlebots.pit.updates/release/BattleBots.apk", intent.getDataString());
        try (InputStream stream = app.getContentResolver().openInputStream(intent.getData())) {
            assertEquals(42, stream.read());
        }
        assertThrows(IllegalArgumentException.class,
                () -> GameUpdates.installerIntent(app, new File(app.getCacheDir(), "elsewhere.apk")));
    }
}
