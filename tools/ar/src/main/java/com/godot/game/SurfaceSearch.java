package com.godot.game;

import com.google.ar.core.*;

/** Only used before the fight. Never requests a depth stream or CPU image. */
final class SurfaceSearch {
    static final int SCAN = 1, SMALL = 2, PREVIEW = 3, LOCKED = 4, ASSISTED = 6, STEADY = 10;
    static final int FAR_PREVIEW = 11, EXTENDED = 12;
    static final float AIM_Y = .62f;
    private final GroundReach floor = new GroundReach();
    private long timestamp;
    int coverage;
    // Keep the last displayed target briefly through missed rays and the
    // motion of pressing Place. Do not anchor a new hit the user never saw.
    private static final long HOLD_NS = 200_000_000L;
    private static final float[] PROBES = {0, -.085f, -.085f, 0, .085f, 0, 0, .085f};
    private final Footprint patch = new Footprint();
    private final Footprint.Evidence points = new Footprint.Evidence();
    Pose preview;
    private Plane surface;
    int previewState;
    private int previewSize, probeIndex, lastSearch = SCAN;
    private long observed;
    private float featureHeight;
    private final float[] axis = new float[3];

    void reset() {
        preview = null;
        surface = null;
        previewState = SCAN;
        points.clear();
        floor.clear();
        timestamp = observed = 0;
        coverage = 0;
        probeIndex = 0;
        lastSearch = SCAN;
    }

    private boolean fresh(long now) {
        return preview != null && now >= observed && now - observed <= HOLD_NS
                && (surface == null || GroundReach.tracking(surface))
                && (previewState != EXTENDED || Math.abs(surface.getCenterPose().ty()-preview.ty()) <= .04f);
    }

    private void show(Pose target, Plane plane, int result, int mapped, long now) {
        preview = target;
        surface = plane;
        observed = now;
        previewState = result;
        coverage = mapped;
    }

    private Pose facing(Pose eye) {
        eye.getTransformedAxis(0, 1, axis, 0);
        double half = Math.atan2(-axis[2], axis[0]) * .5;
        return Pose.makeRotation(0, (float)Math.sin(half), 0, (float)Math.cos(half));
    }

    private int probe(Frame frame, Pose eye, float x, float y, float radius) {
        Pose feature = null;
        float range = 0;
        int hint = SCAN;
        for (HitResult hit : frame.hitTest(x, y)) {
            Trackable trackable = hit.getTrackable();
            if (trackable.getTrackingState() != TrackingState.TRACKING) continue;
            Pose p = hit.getHitPose();
            if (eye.ty() - p.ty() < .075f) continue;
            if (trackable instanceof Point) {
                Point point = (Point)trackable;
                if (feature == null && point.getOrientationMode() == Point.OrientationMode.ESTIMATED_SURFACE_NORMAL) {
                    p.getTransformedAxis(1, 1, axis, 0);
                    if (axis[1] >= .97f) {
                        feature = p;
                        range = hit.getDistance();
                    }
                }
                continue;
            }
            if (!(trackable instanceof Plane)) continue;
            Plane plane = (Plane)trackable;
            if (plane.getType() != Plane.Type.HORIZONTAL_UPWARD_FACING
                    || plane.getSubsumedBy() != null || !plane.isPoseInPolygon(p)) continue;
            // Do not skip through a nearer tabletop to put the bots on the floor.
            if (feature != null && feature.ty() > p.ty() + .10f) break;
            if (previewState != EXTENDED && fresh(timestamp) && p.ty() < preview.ty() - .15f) return previewState;
            Pose center = plane.getCenterPose();
            Pose inverse = center.inverse();
            Pose local = inverse.compose(p);
            int fit = patch.locate(plane.getPolygon(), local.tx(), local.tz(), radius, hit.getDistance());
            if (fit == Footprint.NONE) {
                hint = SMALL;
                break;
            }
            Pose target = center.compose(Pose.makeTranslation(patch.x, 0, patch.z))
                    .extractTranslation().compose(facing(eye));
            int mapped = -1;
            if (fit == Footprint.PARTIAL) {
                inverse.compose(target).getTransformedAxis(0, 1, axis, 0);
                mapped = patch.mappedArcs(radius, axis[0], axis[2]);
            }
            points.clear();
            show(target, plane, fit == Footprint.FULL ? PREVIEW : ASSISTED, mapped, timestamp);
            return previewState;
        }
        if (feature == null) return hint;
        feature.getTransformedAxis(1, 1, axis, 0);
        featureHeight = feature.ty();
        if (!points.observe(timestamp, feature.tx(), feature.ty(), feature.tz(), axis[1], range)) return STEADY;
        show(feature.extractTranslation().compose(facing(eye)), null, ASSISTED, 0, timestamp);
        return ASSISTED;
    }

    // A world anchor lets a feature point leave the frame. For planes,
    // retain the same plane-relative tracking as fully mapped fights.
    Anchor anchor(Session session) {
        return surface == null ? session.createAnchor(preview) : surface.createAnchor(preview);
    }

    int update(Frame frame, Pose eye, int diameterCm, boolean place, int width, int height,
               Session session, float[] projection) {
        long now = frame.getTimestamp();
        if (previewSize != diameterCm || now < timestamp) {
            reset();
            previewSize = diameterCm;
        }
        boolean newImage = timestamp != now;
        timestamp = now;
        if (place && fresh(timestamp)) return LOCKED;
        if (diameterCm == 0) {
            // Far mode keeps a local, gravity-aligned reference by the observer.
            // Godot offsets the fight along the calibrated display ray. Distant
            // pavement need not appear in ARCore's local plane map.
            show(eye.extractTranslation(), null, FAR_PREVIEW, 0, timestamp);
            return FAR_PREVIEW;
        }
        if (!newImage) return fresh(timestamp) ? previewState : lastSearch;
        float radius = diameterCm * .005f;
        int result = probe(frame, eye, width * .5f, height * AIM_Y, radius);
        // A direct hit always wins. On a miss, use the actual measured
        // floor height before snapping to a different spot off the reticle.
        if (result == PREVIEW || result == ASSISTED) return result;
        boolean held = previewState != EXTENDED && fresh(timestamp);
        if (result == SCAN || result == STEADY) {
            Plane plane = floor.project(session, eye, projection, timestamp);
            // Never project through an emerging tabletop or a higher preview.
            if (plane != null && (result != STEADY || Math.abs(featureHeight-floor.target.ty()) < .08f)
                    && (!held || Math.abs(preview.ty()-floor.target.ty()) < .08f)) {
                points.clear();
                show(floor.target.compose(facing(eye)), plane, EXTENDED, 0, timestamp);
                return EXTENDED;
            }
            // Avoid snapping to the foreground while validating a floor.
            if (floor.checking()) result = STEADY;
        }
        if (held) return previewState;
        if (previewState == EXTENDED) {
            preview = null;
            surface = null;
        }
        if (result == SCAN) {
            float x = width * .5f + height * PROBES[probeIndex];
            float y = height * (AIM_Y + PROBES[probeIndex+1]);
            result = probe(frame, eye, x, y, radius);
            // Follow promising neighbouring features on consecutive camera
            // images. Rotating away used to lose them at low camera rates.
            if (result != STEADY) probeIndex = (probeIndex + 2) % PROBES.length;
        }
        lastSearch = result == STEADY || result == SMALL ? result : SCAN;
        return result;
    }
}
