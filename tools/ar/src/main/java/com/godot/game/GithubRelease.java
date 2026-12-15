package com.godot.game;

import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

import java.io.*;
import java.net.*;
import java.nio.charset.StandardCharsets;
import java.security.*;
import java.util.function.IntConsumer;
import javax.net.ssl.HttpsURLConnection;

/** Only the regular APK asset on this game's latest published GitHub release. */
final class GithubRelease {
    private static final String REPO = "jpcpais01/battlebots-game";
    private static final String API = "https://api.github.com/repos/" + REPO + "/releases/latest";
    private static final String VERSION = "[0-9]{1,5}\\.[0-9]{1,5}\\.[0-9]{1,5}";
    final String version, url, sha;
    final int bytes;

    static final class Pending extends IOException {}
    static final class Limited extends IOException {}

    private GithubRelease(String version, String url, String sha, int bytes) {
        this.version = version;
        this.url = url;
        this.sha = sha;
        this.bytes = bytes;
    }

    static boolean newer(String candidate, String current) {
        if (!candidate.matches(VERSION) || !current.matches(VERSION))
            throw new IllegalArgumentException("Invalid release version");
        String[] a = candidate.split("\\."), b = current.split("\\.");
        for (int i = 0; i < 3; i++) {
            int diff = Integer.parseInt(a[i]) - Integer.parseInt(b[i]);
            if (diff != 0) return diff > 0;
        }
        return false;
    }

    static GithubRelease parse(JSONObject release, String installed) throws JSONException, Pending {
        String tag = release.getString("tag_name");
        if (!tag.startsWith("v") || release.getBoolean("draft") || release.getBoolean("prerelease"))
            throw new IllegalArgumentException("Invalid release");
        String version = tag.substring(1);
        if (!newer(version, installed)) return null;
        String link = "https://github.com/" + REPO + "/releases/download/" + tag + "/BattleBots.apk";
        JSONArray files = release.getJSONArray("assets");
        for (int i = 0; i < files.length(); i++) {
            JSONObject file = files.getJSONObject(i);
            if (!"BattleBots.apk".equals(file.getString("name"))) continue;
            if (!"uploaded".equals(file.getString("state"))) break;
            long bytes = file.getLong("size");
            String hash = file.getString("digest");
            if (!link.equals(file.getString("browser_download_url")) || bytes < 1
                    || bytes > 512L * 1024 * 1024 || !hash.matches("sha256:[0-9a-f]{64}"))
                throw new SecurityException("Invalid asset");
            return new GithubRelease(version, link, hash.substring(7), (int) bytes);
        }
        // GitHub attaches the APK in a workflow just after publishing.
        throw new Pending();
    }

    private static HttpsURLConnection connect(String link) throws IOException {
        URL url = new URL(link);
        for (int i = 0; i < 4; i++) {
            String host = url.getHost();
            if (!"https".equals(url.getProtocol()) || url.getUserInfo() != null
                    || (!host.equals("github.com") && !host.equals("api.github.com")
                    && !host.equals("release-assets.githubusercontent.com")
                    && !host.equals("objects.githubusercontent.com")))
                throw new SecurityException("Unexpected release host");
            HttpsURLConnection conn = (HttpsURLConnection) url.openConnection();
            conn.setInstanceFollowRedirects(false);
            conn.setConnectTimeout(12000);
            conn.setReadTimeout(20000);
            conn.setUseCaches(false);
            conn.setRequestProperty("User-Agent", "BattleBots-Android");
            conn.setRequestProperty("Accept-Encoding", "identity");
            try {
                int status = conn.getResponseCode();
                if (status == 200) return conn;
                if (status == 429 || status == 403) throw new Limited();
                String next = conn.getHeaderField("Location");
                if (status < 300 || status >= 400 || next == null) throw new IOException("HTTP " + status);
                url = new URL(url, next);
            } catch (IOException | RuntimeException e) {
                conn.disconnect();
                throw e;
            }
            conn.disconnect();
        }
        throw new IOException("Too many redirects");
    }

    static GithubRelease latest(String installed) throws IOException, JSONException {
        HttpsURLConnection conn = connect(API);
        try (InputStream in = conn.getInputStream()) {
            ByteArrayOutputStream data = new ByteArrayOutputStream();
            byte[] buf = new byte[8192];
            for (int n; (n = in.read(buf)) != -1;) {
                if (data.size() + n > 512 * 1024) throw new IOException("Oversized metadata");
                data.write(buf, 0, n);
            }
            return parse(new JSONObject(new String(data.toByteArray(), StandardCharsets.UTF_8)), installed);
        } finally {
            conn.disconnect();
        }
    }

    void download(File target, IntConsumer progress) throws IOException {
        HttpsURLConnection conn = connect(url);
        try (InputStream in = conn.getInputStream(); OutputStream out = new FileOutputStream(target)) {
            transfer(in, out, progress);
        } finally {
            conn.disconnect();
        }
    }

    void transfer(InputStream in, OutputStream out, IntConsumer progress) throws IOException {
        MessageDigest hash;
        try {
            hash = MessageDigest.getInstance("SHA-256");
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException(e);
        }
        byte[] buffer = new byte[65536];
        int total = 0;
        for (int n; (n = in.read(buffer)) != -1;) {
            if (Thread.currentThread().isInterrupted()) throw new InterruptedIOException();
            total += n;
            if (total > bytes) throw new SecurityException("Oversized APK");
            if (out != null) out.write(buffer, 0, n);
            hash.update(buffer, 0, n);
            progress.accept(total);
        }
        if (total != bytes) throw new EOFException();
        StringBuilder hex = new StringBuilder();
        for (byte b : hash.digest()) hex.append(Integer.toHexString((b & 255) + 256).substring(1));
        if (!sha.contentEquals(hex)) throw new SecurityException("APK checksum mismatch");
    }
}
