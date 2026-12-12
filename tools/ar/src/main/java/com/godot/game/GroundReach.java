package com.godot.game;

import com.google.ar.core.*;

/** Extend a measured level floor along the display ray, only during placement.
 * The height comes from a live plane. Distance is never a user preset. */
final class GroundReach {
    private static final long QUERY_NS = 250_000_000L;
    private static final float MAX_RANGE = 10.6f, MAX_GAP = 9.6f;
    private final Footprint patch = new Footprint();
    private final float[] display = new float[3], ray = new float[3];
    private long nextQuery, first, last;
    private int samples;
    private float height;
    private Plane candidate;
    Pose target;

    void clear() {
        nextQuery = first = last = 0;
        candidate = null;
        target = null;
        samples = 0;
    }

    static boolean tracking(Plane plane) {
        return plane.getTrackingState() == TrackingState.TRACKING
                && plane.getType() == Plane.Type.HORIZONTAL_UPWARD_FACING
                && plane.getSubsumedBy() == null;
    }

    // Return the distance left beyond the observed patch, or infinity if
    // the floor does not provide relevant support in this direction.
    private float gap(Plane plane, Pose eye, float horizontal) {
        if (!tracking(plane)) return Float.POSITIVE_INFINITY;
        Pose center = plane.getCenterPose();
        float drop = eye.ty() - center.ty();
        if (!(drop >= 1.0f && drop <= 2.35f)) return Float.POSITIVE_INFINITY;
        float scale = -drop / ray[1];
        float range = scale * horizontal;
        if (!(range >= 1.8f && range <= MAX_RANGE)) return Float.POSITIVE_INFINITY;
        Pose inverse = center.inverse();
        Pose local = inverse.compose(eye);
        // Upward horizontal planes can rotate around Y as the map expands.
        Pose end = inverse.compose(Pose.makeTranslation(
                eye.tx()+scale*ray[0], center.ty(), eye.tz()+scale*ray[2]));
        float support = patch.support(plane.getPolygon(), local.tx(), local.tz(), end.tx(), end.tz());
        return support < 0 ? Float.POSITIVE_INFINITY : (1 - support) * range;
    }

    boolean checking() { return samples > 0 && target == null; }

    Plane project(Session session, Pose eye, float[] projection, long now) {
        // Inverse asymmetric projection at (0.5, AIM_Y), in display axes.
        display[0] = projection[8] / projection[0];
        display[1] = (1 - 2*SurfaceSearch.AIM_Y + projection[9]) / projection[5];
        display[2] = -1;
        eye.rotateVector(display, 0, ray, 0);
        float horizontal = (float)Math.hypot(ray[0], ray[2]);
        if (!(ray[1] < -.08f * horizontal)) {
            samples = 0;
            target = null;
            return null;
        }

        boolean refresh = now >= nextQuery;
        if (refresh) {
            nextQuery = now + QUERY_NS;
            Plane best = null;
            float closest = MAX_GAP;
            for (Plane plane : session.getAllTrackables(Plane.class)) {
                float distance = gap(plane, eye, horizontal);
                if (distance < closest) {
                    closest = distance;
                    best = plane;
                }
            }
            if (candidate == null || !candidate.equals(best)) {
                samples = 0;
                target = null;
            }
            candidate = best;
        }
        if (candidate == null || (!refresh && !(gap(candidate, eye, horizontal) < MAX_GAP))) {
            samples = 0;
            target = null;
            return null;
        }
        float y = candidate.getCenterPose().ty();
        if (samples == 0 || now - last > 220_000_000L || Math.abs(height-y) > .04f) {
            samples = 0;
            height = y;
            first = now;
            target = null;
        }
        long dt = now - last;
        last = now;
        samples++;
        if (samples < 3 || now - first < 100_000_000L) return null;
        float scale = (y-eye.ty()) / ray[1];
        float x = eye.tx()+scale*ray[0], z = eye.tz()+scale*ray[2];
        // At shallow incidence, small hand tremors can move the ray by
        // tens of centimetres. Dampen only small changes during preview.
        if (target != null && Math.hypot(x-target.tx(), z-target.tz()) < .55) {
            float gain = (float)-Math.expm1(-dt / 85_000_000.);
            x = target.tx() + (x-target.tx())*gain;
            z = target.tz() + (z-target.tz())*gain;
        }
        target = Pose.makeTranslation(x, y, z);
        return candidate;
    }
}
