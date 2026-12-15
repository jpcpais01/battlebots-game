package com.godot.game;

import java.io.*;
import org.json.*;

public final class ReleaseTest {
    interface Attempt { void run() throws Exception; }

    static void refuses(Class<? extends Exception> error, Attempt test) throws Exception {
        try {
            test.run();
            throw new AssertionError("Unexpected success");
        } catch (Exception e) {
            if (!error.isInstance(e)) throw e;
        }
    }

    public static void main(String[] args) throws Exception {
        assert GithubRelease.newer("1.10.0", "1.9.9");
        assert !GithubRelease.newer("1.0.99", "2.0.0");
        JSONObject data = new JSONObject("{\"tag_name\":\"v1.2.3\",\"draft\":false,\"prerelease\":false,\"assets\":[]}");
        assert GithubRelease.parse(data, "1.2.3") == null;
        assert GithubRelease.parse(data, "1.3.0") == null;
        refuses(GithubRelease.Pending.class, () -> GithubRelease.parse(data, "1.1.1"));
        JSONObject asset = new JSONObject().put("name","BattleBots.apk").put("state","uploaded")
                .put("size",3).put("digest","sha256:ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
                .put("browser_download_url","https://github.com/jpcpais01/battlebots-game/releases/download/v1.2.3/BattleBots.apk");
        data.getJSONArray("assets").put(asset);
        GithubRelease release = GithubRelease.parse(data, "1.2.2");
        release.transfer(new ByteArrayInputStream("abc".getBytes()), null, n -> {});
        refuses(EOFException.class, () -> release.transfer(new ByteArrayInputStream(new byte[2]), null, n -> {}));
        for (int size : new int[]{3,4}) {
            refuses(SecurityException.class, () -> release.transfer(new ByteArrayInputStream(new byte[size]), null, n -> {}));
        }
        asset.put("browser_download_url","https://example.com/BattleBots.apk");
        refuses(SecurityException.class, () -> GithubRelease.parse(data, "1.2.2"));
        data.put("prerelease",true);
        refuses(IllegalArgumentException.class, () -> GithubRelease.parse(data, "1.2.2"));
        System.out.println("PASS version ordering, pending release, size, content, SHA-256, source and prerelease checks");
        if (args.length == 1) {
            GithubRelease latest = GithubRelease.latest("0.0.0");
            latest.download(new File(args[0]), n -> {});
            System.out.println("PASS GitHub release v" + latest.version + " downloaded and verified " + latest.bytes + " bytes");
        }
    }
}
