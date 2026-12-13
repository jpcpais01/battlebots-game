package com.godot.game;

import android.Manifest;
import android.app.Activity;
import android.content.pm.PackageManager;
import android.util.Log;
import com.google.ar.core.*;
import static com.godot.game.SurfaceSearch.*;
import com.google.ar.core.exceptions.*;
import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.UsedByGodot;

/** One rear-camera session. Lifecycle callbacks run on Android's UI thread,
 * sample() runs on Godot's GLES thread. No camera images are copied into Godot. */
public final class BattleAR extends GodotPlugin {
    private static final int REQUEST = 4206;
    private static final int BUSY = 0, LOST = 5, DARK = 7, FAST = 8, FEATURES = 9;
    private static final int UNSUPPORTED = -1, DENIED = -2, INSTALL = -3, CAMERA = -4, STOPPED = -5;
    private static final float[] CORNERS = {-1, 1, 1, 1, -1, -1};
    private final float[] uv = new float[6], projection = new float[16];
    // State, 3 UV corners, focal Y + principal point, light RGB, 4x4 view pose, two 16-bit footprint masks.
    // HDR validity, local key direction, power, average and XYZ gradients.
    private final float[] out = new float[50];
    private final RoomLight room = new RoomLight();
    private boolean highQuality;
    private Session session;
    private Anchor anchor;
    private boolean wanted, running, installing, requesting, background;
    private int status, texture, width, height, rotation = -1;
    private long timestamp;

    private final SurfaceSearch search = new SurfaceSearch();

    public BattleAR(Godot godot) { super(godot); }
    @Override public String getPluginName() { return "BattleAR"; }

    @UsedByGodot public synchronized void begin(boolean full) {
        if (wanted) return;
        highQuality = full;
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
                config.setFocusMode(Config.FocusMode.AUTO);
                boolean hdr = highQuality;
                if (hdr) {
                    try {
                        config.setLightEstimationMode(Config.LightEstimationMode.ENVIRONMENTAL_HDR);
                        session.configure(config);
                    } catch (UnsupportedConfigurationException | IllegalArgumentException e) {
                        hdr = false;
                    }
                }
                if (!hdr) {
                    config.setLightEstimationMode(Config.LightEstimationMode.AMBIENT_INTENSITY);
                    session.configure(config);
                }
                room.start(hdr, highQuality);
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
        search.reset();
        room.reset();
        if (running) {
            running = false;
            session.pause();
        }
    }

    @Override public void onMainDestroy() { end(); }

    @UsedByGodot public synchronized void end() {
        wanted = installing = false;
        search.reset();
        room.reset();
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

    @UsedByGodot public synchronized float[] floorLight(float[] ndc) {
        return room.floor(ndc);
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
                search.reset();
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
            if (camera.getTrackingState() != TrackingState.TRACKING) {
                if (anchor != null) return state(LOST);
                search.reset();
                switch (camera.getTrackingFailureReason()) {
                    case INSUFFICIENT_LIGHT: return state(DARK);
                    case EXCESSIVE_MOTION: return state(FAST);
                    case INSUFFICIENT_FEATURES: return state(FEATURES);
                    default: return state(SCAN);
                }
            }
            Pose eye = camera.getDisplayOrientedPose();
            if (anchor == null) {
                int result = search.update(frame, eye, diameterCm, place, width, height, session, projection);
                if (result == LOCKED) {
                    anchor = search.anchor(session);
                    search.reset();
                } else if (result == PREVIEW || result == ASSISTED || result == EXTENDED || result == FAR_PREVIEW) {
                    out[29] = search.coverage & 65535;
                    out[30] = search.coverage >>> 16;
                } else return state(result);
            }
            Pose origin = search.preview;
            if (anchor != null) {
                if (anchor.getTrackingState() == TrackingState.STOPPED) return state(STOPPED);
                if (anchor.getTrackingState() != TrackingState.TRACKING) return state(LOST);
                origin = anchor.getPose();
            }
            Pose inverse = origin.inverse();
            inverse.compose(eye).toMatrix(out, 13);
            room.observe(frame, inverse, anchor != null, out);
            return state(anchor == null ? search.previewState : LOCKED);
        } catch (NotTrackingException e) {
            search.reset();
            return state(anchor == null ? SCAN : LOST);
        } catch (Exception | LinkageError e) {
            fail(CAMERA, e);
            return state(status);
        }
    }
}
