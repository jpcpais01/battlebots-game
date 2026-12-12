package com.godot.game;

import com.google.ar.core.*;
import java.util.Arrays;
import java.util.List;
import java.util.Collection;
import java.nio.FloatBuffer;
import static com.godot.game.SurfaceSearch.*;

/** Host test against ARCore's real Pose math. Only sensor and anchor calls are simulated. */
public class SurfaceSearchTest {
    private static final Pose EYE = Pose.makeTranslation(0, 1.4f, 1);
    private static final Anchor ANCHOR = new Anchor() {};
    private static Pose anchored;

    private static class MapSession extends Session {
        Plane[] planes = {};
        int reads;
        @Override public <T extends Trackable> Collection<T> getAllTrackables(Class<T> type) {
            reads++;
            java.util.ArrayList<T> out = new java.util.ArrayList<>();
            for (Plane p : planes) out.add(type.cast(p));
            return out;
        }
    }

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
        final MapSession map = new MapSession();
        float nearbyY;
        Pose eye = EYE;
        final float[] projection = new float[16];
        Image() {
            projection[0] = 1;
            projection[5] = 2;
        }
        long time = 1;
        int calls;
        HitResult[] center = {}, nearby = {};
        @Override public long getTimestamp() { return time; }
        @Override public List<HitResult> hitTest(float x, float y) {
            calls++;
            if (x == 500 && Math.abs(y-310) < .01f) return Arrays.asList(center);
            nearbyY = y;
            return Arrays.asList(nearby);
        }
        int next(SurfaceSearch s, int delay, int size, boolean place) {
            time += delay * 1000000L;
            return s.update(this, eye, size, place, 1000, 500, map, projection);
        }
    }

    private static Pose aim(float distance) {
        double pitch = Math.atan(.12) - Math.atan2(1.4, distance);
        return EYE.compose(Pose.makeRotation((float)Math.sin(pitch*.5),0,0,(float)Math.cos(pitch*.5)));
    }

    private static void groundReach() {
        for (int size : new int[]{45,90,300}) {
            for (float distance : new float[]{3,4,5,8,10}) {
                SurfaceSearch search = new SurfaceSearch();
                Image image = new Image();
                Patch floor = new Patch(0) {
                    @Override public Pose getCenterPose() {
                        return Pose.makeTranslation(0,0,-1).compose(Pose.makeRotation(0,.7071068f,0,.7071068f));
                    }
                };
                image.eye = aim(distance);
                image.map.planes = new Plane[]{new Patch(.72f),floor};
                assert image.next(search, 40, size, false) != EXTENDED;
                for (int i=0; i<10; i++) assert image.next(search, 0, size, false) != EXTENDED;
                assert image.next(search, 55, size, false) != EXTENDED;
                assert image.next(search, 55, size, false) == EXTENDED : distance;
                assert image.map.reads == 1 && image.calls <= 6;
                Pose seen = search.preview;
                assert search.coverage == 0 && Math.abs(seen.tz()-(1-distance)) < .001;
                assert Math.abs(seen.tx()) < .001 && Math.abs(seen.ty()) < .001;
                image.eye = aim(distance+.2f);
                assert image.next(search, 33, size, false) == EXTENDED;
                assert seen.tz()-search.preview.tz() > 0 && seen.tz()-search.preview.tz() < .12;
                seen = search.preview;
                image.eye = aim(2);
                assert image.next(search, 33, size, true) == LOCKED;
                assert search.anchor(image.map) == ANCHOR && anchored == seen;
                floor.state = TrackingState.PAUSED;
                assert image.next(search, 35, size, true) != LOCKED;
            }
        }
        Image frame = new Image();
        SurfaceSearch s = new SurfaceSearch();
        frame.eye = aim(5);
        Patch table = new Patch(.72f), floor = new Patch(0);
        frame.map.planes = new Plane[]{table, new Patch(0) {
            @Override public Pose getCenterPose() { return Pose.makeTranslation(3,0,-2); }
        }};
        for (int i=0;i<8;i++) assert frame.next(s,50,300,false)==SCAN;
        frame.map.planes = new Plane[]{floor};
        frame.eye = aim(14);
        for (int i=0;i<8;i++) assert frame.next(s,50,300,false)==SCAN;
        s.reset();
        frame.eye = aim(4);
        frame.projection[8] = .045f;
        for (int i=0;i<4;i++) frame.next(s,50,300,false);
        assert s.previewState == EXTENDED && s.preview.tx() > .17f;
        frame.center = new HitResult[]{hit(table,Pose.makeTranslation(0,.72f,0))};
        assert frame.next(s,33,300,false)==ASSISTED && s.preview.ty()==.72f;
        s.reset();
        frame.center = new HitResult[]{};
        for (int i=0;i<4;i++) frame.next(s,50,300,false);
        assert s.previewState == EXTENDED;
        frame.eye = Pose.makeTranslation(0,1.4f,1).compose(Pose.makeRotation(.3f,0,0,.9539392f));
        assert frame.next(s, 260, 300, true) == SCAN;
        // A small tracked patch near the observer can support a distant aim.
        // A height correction or a subsumed plane must invalidate that estimate.
        s.reset();
        class MovingPatch extends Patch {
            MovingPatch() { super(0); }
            float level;
            Plane replacement;
            @Override public Pose getCenterPose() { return Pose.makeTranslation(0,level,1); }
            @Override public Plane getSubsumedBy() { return replacement; }
        }
        MovingPatch moving = new MovingPatch();
        frame.map.planes = new Plane[]{moving};
        frame.projection[8] = 0;
        frame.eye = aim(10);
        frame.nearby = new HitResult[]{hit(floor,Pose.IDENTITY)};
        for (int i=0;i<4;i++) frame.next(s,40,300,false);
        assert s.previewState == EXTENDED && Math.abs(s.preview.tz()+9) < .01;
        frame.nearby = new HitResult[]{};
        moving.level = .09f;
        assert frame.next(s,40,300,true)==STEADY;
        assert frame.next(s,40,300,true)==STEADY;
        assert frame.next(s,70,300,false)==EXTENDED;
        moving.replacement = floor;
        assert frame.next(s,30,300,true)==SCAN;
        int reads = frame.map.reads;
        assert frame.next(s, 30, 0, true)==FAR_PREVIEW && frame.map.reads==reads;
        System.out.println("PASS 15 floor extensions at 3-10 m, lens offset, filtered aim, exact anchor, table override and rejection");
    }

    public static void main(String[] args) {
        groundReach();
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
        // An oriented point off centre should get consecutive observations,
        // even at 15 fps. Repeated display frames never count twice.
        frame.nearby = new HitResult[]{hit(feature, p)};
        assert frame.next(s, 67, 45, false) == STEADY;
        float y = frame.nearbyY;
        assert frame.next(s, 67, 45, false) == STEADY && frame.nearbyY == y;
        assert frame.next(s, 67, 45, false) == ASSISTED && frame.nearbyY == y;
        frame.nearby = new HitResult[]{};
        s.reset();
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
        int probes = frame.calls;
        Pose window = Pose.makeTranslation(2, 9, -4).compose(Pose.makeRotation(.5f, 0, 0, .8660254f));
        assert s.update(frame, window, 0, true, 1000, 500, frame.map, frame.projection) == FAR_PREVIEW;
        Pose reference = s.preview;
        assert reference.tx() == 2 && reference.ty() == 9 && reference.tz() == -4;
        assert reference.qw() == 1 && s.coverage == 0;
        assert frame.next(s, 30, 0, true) == LOCKED;
        assert s.anchor(new Session() {
            @Override public Anchor createAnchor(Pose pose) { anchored = pose; return ANCHOR; }
        }) == ANCHOR && anchored == reference;
        assert frame.next(s, 250, 0, true) == FAR_PREVIEW && s.preview.ty() == EYE.ty();
        s.reset();
        assert frame.next(s, 10, 0, true) == FAR_PREVIEW && frame.calls == probes;
        frame.center = new HitResult[]{ground};
        assert frame.next(s, 30, 300, true) == ASSISTED && s.preview.ty() == 0;
        System.out.println("PASS table priority, stale taps, 3 m, point and plane anchors, far observer without hit tests, mode switches");
    }
}
