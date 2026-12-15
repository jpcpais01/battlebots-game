package com.godot.game;

import android.app.Activity;
import android.content.Context;
import android.content.Intent;
import android.content.pm.PackageInfo;
import android.content.pm.PackageManager;
import android.content.pm.Signature;
import android.net.Uri;
import android.os.Build;
import android.provider.Settings;
import androidx.core.content.FileProvider;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.UsedByGodot;
import org.json.JSONException;

import java.io.*;
import java.util.concurrent.*;

/** User-initiated only. Godot draws the UI, Android owns permission and installation. */
public final class GameUpdates extends GodotPlugin {
    private final ExecutorService worker = Executors.newSingleThreadExecutor();
    private Future<?> job;
    private int generation;
    private GithubRelease release;
    private String state = "idle";
    private int received;

    public GameUpdates(Godot godot) { super(godot); }
    @Override public String getPluginName() { return "GameUpdates"; }

    @UsedByGodot public synchronized String status() {
        return state + (release == null ? "||0|0" :
                "|" + release.version + "|" + release.bytes + "|" + received);
    }

    @UsedByGodot public synchronized void cancel() {
        generation++;
        if (job != null) job.cancel(true);
        release = null;
        received = 0;
        state = "idle";
    }

    @Override public synchronized void onMainDestroy() {
        cancel();
        worker.shutdownNow();
    }

    @UsedByGodot public synchronized void check() {
        cancel();
        start(null);
    }

    @UsedByGodot public synchronized void download() {
        if (state.equals("offer")) start(release);
    }

    private void start(GithubRelease requested) {
        Activity activity = getActivity();
        if (activity == null || worker.isShutdown()) {
            state = "error";
            return;
        }
        Context context = activity.getApplicationContext();
        int id = ++generation;
        state = requested == null ? "checking" : "downloading";
        job = worker.submit(() -> update(context, requested, id));
    }

    private synchronized void publish(int id, String next, GithubRelease item, int count) {
        if (generation == id) {
            state = next;
            release = item;
            received = count;
        }
    }

    private static File apk(Context context) {
        return new File(context.getCacheDir(), "updates/BattleBots.apk");
    }

    private void update(Context context, GithubRelease requested, int id) {
        File file = apk(context);
        File part = new File(file.getParentFile(), "partial.apk");
        try {
            part.delete();
            PackageManager pm = context.getPackageManager();
            PackageInfo installed = pm.getPackageInfo(context.getPackageName(), signatureFlags());
            GithubRelease item = requested == null ? GithubRelease.latest(installed.versionName) : requested;
            if (item == null) {
                file.delete();
                publish(id, "current", null, 0);
                return;
            }
            if (requested == null) {
                // Activity recreation during Android settings should not cost another download.
                if (file.length() == item.bytes) {
                    publish(id, "verifying", item, item.bytes);
                    try (InputStream input = new FileInputStream(file)) {
                        item.transfer(input, null, n -> {});
                        verify(pm, installed, file, item.version);
                        publish(id, needsPermission(context) ? "permission" : "ready", item, item.bytes);
                        return;
                    } catch (SecurityException invalid) {
                        file.delete();
                    }
                }
                file.delete();
                publish(id, "offer", item, 0);
                return;
            }

            File dir = file.getParentFile();
            if ((!dir.isDirectory() && !dir.mkdirs()) || dir.getUsableSpace() < 2L * item.bytes) {
                publish(id, "storage", item, 0);
                return;
            }
            item.download(part, n -> publish(id, "downloading", item, n));
            publish(id, "verifying", item, item.bytes);
            verify(pm, installed, part, item.version);
            if (!part.renameTo(file)) throw new IOException("Unable to keep download");
            publish(id, needsPermission(context) ? "permission" : "ready", item, item.bytes);
        } catch (GithubRelease.Pending e) {
            publish(id, "pending", null, 0);
        } catch (GithubRelease.Limited e) {
            publish(id, "limited", null, 0);
        } catch (SecurityException | JSONException | IllegalArgumentException e) {
            publish(id, "invalid", null, 0);
        } catch (IOException | PackageManager.NameNotFoundException | RuntimeException e) {
            publish(id, "error", null, 0);
        } finally {
            part.delete();
        }
    }

    @SuppressWarnings("deprecation")
    private static int signatureFlags() {
        return Build.VERSION.SDK_INT >= 28 ? PackageManager.GET_SIGNING_CERTIFICATES : PackageManager.GET_SIGNATURES;
    }

    @SuppressWarnings("deprecation")
    private static Signature signer(PackageInfo info) {
        Signature[] certs = Build.VERSION.SDK_INT >= 28
                ? (info.signingInfo == null ? null : info.signingInfo.getApkContentsSigners()) : info.signatures;
        if (certs == null || certs.length != 1) throw new SecurityException("Missing or multiple signers");
        return certs[0];
    }

    @SuppressWarnings("deprecation")
    private static long code(PackageInfo info) {
        return Build.VERSION.SDK_INT >= 28 ? info.getLongVersionCode() : info.versionCode;
    }

    static void verify(PackageManager pm, PackageInfo installed, File file, String version) {
        PackageInfo candidate = pm.getPackageArchiveInfo(file.getPath(), signatureFlags());
        if (candidate == null || !installed.packageName.equals(candidate.packageName)
                || !version.equals(candidate.versionName) || code(candidate) <= code(installed)
                || !signer(installed).equals(signer(candidate))) {
            throw new SecurityException("Not a compatible BattleBots update");
        }
    }

    @UsedByGodot public synchronized void install() {
        if (!state.equals("ready") && !state.equals("permission")) return;
        int id = generation;
        runOnUiThread(() -> openInstaller(id));
    }

    private static boolean needsPermission(Context a) {
        return Build.VERSION.SDK_INT >= 26 && !a.getPackageManager().canRequestPackageInstalls();
    }

    @Override public synchronized void onMainResume() {
        Activity a = getActivity();
        if (state.equals("permission") && a != null && !needsPermission(a)) state = "ready";
    }

    static Intent installerIntent(Context context, File file) {
        if (needsPermission(context)) {
            return new Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                    Uri.parse("package:" + context.getPackageName()));
        }
        Uri uri = FileProvider.getUriForFile(context, context.getPackageName() + ".updates", file);
        return new Intent(Intent.ACTION_VIEW)
                .setDataAndType(uri, "application/vnd.android.package-archive")
                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
    }

    private synchronized void openInstaller(int id) {
        Activity a = getActivity();
        if (id != generation || a == null || a.isFinishing()) return;
        try {
            File file = apk(a);
            if (file.length() != release.bytes) {
                state = "error";
                return;
            }
            Intent intent = installerIntent(a, file);
            // Returning from either system screen must never auto-install.
            state = Intent.ACTION_VIEW.equals(intent.getAction()) ? "ready" : "permission";
            a.startActivity(intent);
        } catch (RuntimeException e) {
            state = "installer";
        }
    }
}
