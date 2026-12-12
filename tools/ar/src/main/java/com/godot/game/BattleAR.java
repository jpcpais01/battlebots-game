package com.godot.game;

import android.Manifest;
import android.app.Activity;
import android.content.pm.PackageManager;
import android.util.Log;
import com.google.ar.core.*;
import com.google.ar.core.exceptions.*;
import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.UsedByGodot;

/** One rear-camera session. Lifecycle callbacks run on Android's UI thread,
 * sample() runs on Godot's GLES thread. No CPU camera images cross JNI. */
public final class BattleAR extends GodotPlugin {
    private static final int REQUEST = 4206;
    private static final int BUSY = 0, SCAN = 1, SMALL = 2, PREVIEW = 3, LOCKED = 4, LOST = 5;
    private static final int UNSUPPORTED = -1, DENIED = -2, INSTALL = -3, CAMERA = -4, STOPPED = -5;
    private static final float[] CORNERS = {-1, 1, 1, 1, -1, -1};
    private final float[] uv = new float[6], projection = new float[16], tint = new float[4];
    // State, 3 UV corners, focal Y + principal point, light RGB, 4x4 view pose.
    private final float[] out = new float[29];
    private Session session;
    private Anchor anchor;
    private boolean wanted, running, installing, requesting, background;
    private int status, texture, width, height, rotation = -1;
    private long timestamp;

    public BattleAR(Godot godot) { super(godot); }
    @Override public String getPluginName() { return "BattleAR"; }

    @UsedByGodot public synchronized void begin() {
        if (wanted) return;
        wanted = true;
        status = BUSY;
        runOnUiThread(this::open);
    }

    private synchronized void open() {
        Activity a = getActivity();
        if (!wanted || background || running || requesting || a == null) return;
        try {
            if (a.checkSelfPermission(Manifest.permission.CAMERA) != PackageManager.PERMISSION_GRANTED) {
                requesting = true;
                a.requestPermissions(new String[]{Manifest.permission.CAMERA}, REQUEST);
                return;
            }
            if (session == null) {
                ArCoreApk apk = ArCoreApk.getInstance();
                if (apk.checkAvailability(a) == ArCoreApk.Availability.UNSUPPORTED_DEVICE_NOT_CAPABLE) {
                    status = UNSUPPORTED;
                    wanted = false;
                    return;
                }
                if (apk.requestInstall(a, !installing) == ArCoreApk.InstallStatus.INSTALL_REQUESTED) {
                    installing = true;
                    return;
                }
                installing = false;
                session = new Session(a);
                Config config = new Config(session);
                config.setPlaneFindingMode(Config.PlaneFindingMode.HORIZONTAL);
                config.setUpdateMode(Config.UpdateMode.LATEST_CAMERA_IMAGE);
                config.setLightEstimationMode(Config.LightEstimationMode.AMBIENT_INTENSITY);
                config.setFocusMode(Config.FocusMode.AUTO);
                session.configure(config);
            }
            session.resume();
            running = true;
            texture = width = height = 0;
            timestamp = 0;
            status = BUSY;
        } catch (UnavailableDeviceNotCompatibleException e) {
            fail(UNSUPPORTED, e);
        } catch (UnavailableException e) {
            fail(INSTALL, e);
        } catch (SecurityException e) {
            fail(DENIED, e);
        } catch (Exception | LinkageError e) {
            fail(CAMERA, e);
        }
    }

    @Override public synchronized void onMainRequestPermissionsResult(int code, String[] names, int[] grants) {
        if (code != REQUEST) return;
        requesting = false;
        if (!wanted) return;
        if (grants.length == 0 || grants[0] != PackageManager.PERMISSION_GRANTED) {
            status = DENIED;
            wanted = false;
        } else open();
    }

    @Override public synchronized void onMainResume() {
        background = false;
        if (wanted) open();
    }

    @Override public synchronized void onMainPause() {
        background = true;
        if (running) {
            running = false;
            session.pause();
        }
    }

    @Override public void onMainDestroy() { end(); }

    @UsedByGodot public synchronized void end() {
        wanted = installing = false;
        if (anchor != null) anchor.detach();
        anchor = null;
        if (running) session.pause();
        running = false;
        if (session != null) {
            Session old = session;
            session = null;
            // Closing the native tracker can take several seconds.
            new Thread(old::close, "BattleAR-close").start();
        }
    }

    private void fail(int code, Throwable cause) {
        Log.w("BattleAR", "AR session unavailable", cause);
        status = code;
        end();
    }

    private float[] state(int value) {
        out[0] = value;
        return out;
    }

    @UsedByGodot public synchronized float[] sample(int id, int w, int h, int diameterCm, boolean place) {
        if (!running || id == 0 || w < 1 || h < 1) return state(status);
        try {
            if (texture != id) {
                session.setCameraTextureName(id);
                texture = id;
            }
            int r = getActivity().getWindowManager().getDefaultDisplay().getRotation();
            if (w != width || h != height || rotation != r) {
                session.setDisplayGeometry(r, w, h);
                width = w;
                height = h;
                rotation = r;
                timestamp = 0;
            }
            Frame frame = session.update();
            if (frame.getTimestamp() == 0) return state(BUSY);
            Camera camera = frame.getCamera();
            if (timestamp == 0 || frame.hasDisplayGeometryChanged()) {
                frame.transformCoordinates2d(Coordinates2d.OPENGL_NORMALIZED_DEVICE_COORDINATES,
                        CORNERS, Coordinates2d.TEXTURE_NORMALIZED, uv);
                System.arraycopy(uv, 0, out, 1, 6);
                camera.getProjectionMatrix(projection, 0, .02f, 60f);
                out[7] = projection[5];
                out[8] = projection[8];
                out[9] = projection[9];
            }
            timestamp = frame.getTimestamp();
            if (camera.getTrackingState() != TrackingState.TRACKING)
                return state(anchor == null ? SCAN : LOST);
            Pose eye = camera.getDisplayOrientedPose();
            Pose origin = null;
            if (anchor == null) {
                for (HitResult hit : frame.hitTest(w * .5f, h * .62f)) {
                    if (!(hit.getTrackable() instanceof Plane)) continue;
                    Plane plane = (Plane) hit.getTrackable();
                    Pose p = hit.getHitPose();
                    if (plane.getType() != Plane.Type.HORIZONTAL_UPWARD_FACING
                            || plane.getTrackingState() != TrackingState.TRACKING
                            || !plane.isPoseInPolygon(p) || eye.ty() <= p.ty()) continue;
                    Pose local = plane.getCenterPose().inverse().compose(p);
                    if (!Footprint.fits(plane.getPolygon(), local.tx(), local.tz(), diameterCm * .005f))
                        return state(SMALL);
                    // Face the opening line of fighters toward the spectator, then
                    // keep the entire fight in that one anchored coordinate frame.
                    // Use the display right vector even when aiming straight down.
                    float[] right = eye.getXAxis();
                    double half = Math.atan2(-right[2], right[0]) * .5;
                    origin = p.extractTranslation().compose(Pose.makeRotation(
                            0, (float)Math.sin(half), 0, (float)Math.cos(half)));
                    if (place) anchor = plane.createAnchor(origin);
                    break;
                }
                if (origin == null) return state(SCAN);
            }
            if (anchor != null) {
                if (anchor.getTrackingState() == TrackingState.STOPPED) return state(STOPPED);
                if (anchor.getTrackingState() != TrackingState.TRACKING) return state(LOST);
                origin = anchor.getPose();
            }
            LightEstimate light = frame.getLightEstimate();
            boolean valid = light.getState() == LightEstimate.State.VALID;
            if (valid) light.getColorCorrection(tint, 0);
            for (int i = 0; i < 3; i++)
                out[10+i] = valid ? Math.max(.6f, Math.min(1.35f, tint[i] * tint[3] / .466f)) : 1f;
            origin.inverse().compose(eye).toMatrix(out, 13);
            return state(anchor == null ? PREVIEW : LOCKED);
        } catch (Exception | LinkageError e) {
            fail(CAMERA, e);
            return state(status);
        }
    }
}
