package com.godot.game;

import com.google.ar.core.*;
import java.util.Arrays;
import java.util.List;
import java.nio.FloatBuffer;
import static com.godot.game.SurfaceSearch.*;

/** Host test against ARCore's real Pose math. Only sensor and anchor calls are simulated. */
public class SurfaceSearchTest {
    private static final Pose EYE = Pose.makeTranslation(0, 1.4f, 1);
    private static final Anchor ANCHOR = new Anchor() {};
    private static Pose anchored;

    private static class Patch extends Plane {
        private final float y;
        TrackingState state = TrackingState.TRACKING;
        Patch(float y) { this.y = y; }
        @Override public Plane.Type getType() { return Plane.Type.HORIZONTAL_UPWARD_FACING; }
        @Override public TrackingState getTrackingState() { return state; }
        @Override public Plane getSubsumedBy() { return null; }
        @Override public boolean isPoseInPolygon(Pose p) { return true; }
        @Override public Pose getCenterPose() { return Pose.makeTranslation(0, y, 0); }
        @Override public FloatBuffer getPolygon() {
            return FloatBuffer.wrap(new float[]{-.6f,-.35f,.6f,-.35f,.6f,.35f,-.6f,.35f});
        }
        @Override public Anchor createAnchor(Pose p) { anchored = p; return ANCHOR; }
    }

    private static HitResult hit(Trackable object, Pose pose) {
        return new HitResult() {
            @Override public Trackable getTrackable() { return object; }
            @Override public Pose getHitPose() { return pose; }
            @Override public float getDistance() { return 1.2f; }
        };
    }

    private static class Image extends Frame {
        long time = 1;
        int calls;
        HitResult[] center = {}, nearby = {};
        @Override public long getTimestamp() { return time; }
        @Override public List<HitResult> hitTest(float x, float y) {
            calls++;
            return Arrays.asList(x == 500 && Math.abs(y-310) < .01f ? center : nearby);
        }
        int next(SurfaceSearch s, int delay, int size, boolean place) {
            time += delay * 1000000L;
            return s.update(this, EYE, size, place, 1000, 500);
        }
    }

    public static void main(String[] args) {
        SurfaceSearch s = new SurfaceSearch();
        Image frame = new Image();
        Patch table = new Patch(.72f), floor = new Patch(0);
        HitResult top = hit(table, Pose.makeTranslation(.42f, .72f, 0));
        HitResult ground = hit(floor, Pose.IDENTITY);
        frame.nearby = new HitResult[]{top};
        assert frame.next(s, 0, 45, false) == PREVIEW && frame.calls == 2;
        assert Math.abs(s.preview.tx()-.375f) < .001f && s.coverage == -1;
        // A repeated render frame must not advance recognition or probe again.
        assert frame.next(s, 0, 45, false) == PREVIEW && frame.calls == 2;
        frame.center = new HitResult[]{ground};
        assert frame.next(s, 50, 45, false) == PREVIEW && s.preview.ty() == .72f;
        Pose displayed = s.preview;
        assert frame.next(s, 40, 45, true) == LOCKED;
        assert s.anchor(null) == ANCHOR && anchored == displayed;
        assert frame.next(s, 30, 300, true) == ASSISTED && s.preview.ty() == 0;
        assert s.coverage == 0;
        frame.center = new HitResult[]{};
        frame.nearby = new HitResult[]{};
        assert frame.next(s, 75, 300, false) == ASSISTED;
        assert frame.next(s, 180, 300, true) == SCAN;
        frame.center = new HitResult[]{top};
        assert frame.next(s, 40, 90, false) == ASSISTED;
        table.state = TrackingState.PAUSED;
        assert frame.next(s, 40, 90, true) == SCAN;
        s.reset();
        Point feature = new Point() {
            @Override public OrientationMode getOrientationMode() { return OrientationMode.ESTIMATED_SURFACE_NORMAL; }
            @Override public TrackingState getTrackingState() { return TrackingState.TRACKING; }
        };
        Pose p = Pose.makeTranslation(.05f,.75f,0);
        frame.center = new HitResult[]{hit(feature, p), ground};
        assert frame.next(s, 30, 45, false) == STEADY;
        assert frame.next(s, 60, 45, false) == STEADY;
        assert frame.next(s, 65, 45, false) == ASSISTED;
        assert s.preview.ty() == .75f && s.coverage == 0;
        assert frame.next(s, 30, 45, true) == LOCKED;
        assert s.anchor(new Session() {
            @Override public Anchor createAnchor(Pose pose) { anchored = pose; return ANCHOR; }
        }) == ANCHOR && anchored == s.preview;
        s.reset();
        frame.center = new HitResult[]{hit(feature, p.compose(Pose.makeRotation(.7071f, 0, 0, .7071f)))};
        for (int i = 0; i < 10; i++) assert frame.next(s, 40, 45, false) == SCAN;
        System.out.println("PASS reticle misses, repeated frames, table priority, last preview, stale taps, 3 m, point and plane anchors");
    }
}
