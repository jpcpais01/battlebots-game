package com.godot.game;

import java.nio.FloatBuffer;

/** Horizontal ARCore patches. All distances are metres in plane coordinates. */
final class Footprint {
    static final int NONE = 0, PARTIAL = 1, FULL = 2;
    static final int SEGMENTS = 32;
    private static final float[] COS = new float[SEGMENTS], SIN = new float[SEGMENTS];
    static {
        for (int i = 0; i < SEGMENTS; i++) {
            double angle = i * Math.PI * 2 / SEGMENTS;
            COS[i] = (float)Math.cos(angle);
            SIN[i] = (float)Math.sin(angle);
        }
    }

    // Reuse the normalised inward half-planes for every test of this frame.
    private float[] lines = new float[96];
    private int count;
    private float squareMetres;
    float x, z;

    private boolean read(FloatBuffer polygon) {
        count = 0;
        int n = polygon.limit();
        if (n < 6 || (n & 1) != 0) return false;
        float area = 0;
        for (int i = 0, j = n - 2; i < n; j = i, i += 2)
            area += polygon.get(j) * polygon.get(i+1) - polygon.get(i) * polygon.get(j+1);
        if (!Float.isFinite(area) || Math.abs(area) < 1e-6f) return false;
        squareMetres = .5f * Math.abs(area);
        if (lines.length < n * 3 / 2) lines = new float[n * 3 / 2];
        for (int i = 0, j = n - 2; i < n; j = i, i += 2) {
            float ax = polygon.get(j), az = polygon.get(j+1);
            float dx = polygon.get(i) - ax, dz = polygon.get(i+1) - az;
            float length = (float)Math.sqrt(dx * dx + dz * dz);
            if (length < 1e-5f) continue;
            float nx = -dz * Math.signum(area) / length, nz = dx * Math.signum(area) / length;
            lines[count++] = nx;
            lines[count++] = nz;
            lines[count++] = nx * ax + nz * az;
        }
        return count >= 9;
    }

    private boolean contains(float px, float pz, float radius) {
        for (int i = 0; i < count; i += 3)
            if (lines[i]*px + lines[i+1]*pz - lines[i+2] < radius - 1e-5f) return false;
        return count > 0;
    }

    static boolean fits(FloatBuffer polygon, float x, float z, float radius) {
        Footprint f = new Footprint();
        return radius > 0 && Float.isFinite(x) && Float.isFinite(z)
                && f.read(polygon) && f.contains(x, z, radius);
    }

    // Nudge towards the nearest usable interior. A bounded number of passes
    // handles clipped corners. Always recheck the result before claiming a fit.
    private boolean inset(float px, float pz, float radius, float limit) {
        x = px;
        z = pz;
        for (int pass = 0; pass < 5; pass++) {
            boolean moved = false;
            for (int i = 0; i < count; i += 3) {
                float dx = lines[i], dz = lines[i+1];
                float shift = radius - (dx*x + dz*z - lines[i+2]);
                if (shift <= 1e-5f) continue;
                x += dx * shift;
                z += dz * shift;
                moved = true;
            }
            if ((x-px)*(x-px) + (z-pz)*(z-pz) > limit*limit) return false;
            if (!moved) break;
        }
        return contains(x, z, radius);
    }

    int locate(FloatBuffer polygon, float px, float pz, float radius, float range) {
        if (!(radius > 0 && range > 0) || !Float.isFinite(px) || !Float.isFinite(pz)
                || !read(polygon) || !contains(px, pz, 0)) return NONE;
        float limit = Math.min(range * .105f, radius * .4f);
        if (inset(px, pz, radius, limit)) return FULL;
        // A reliable center is enough to preview at true scale. Never
        // report the surrounding area as mapped on that basis.
        return inset(px, pz, Math.min(.09f, radius * .14f), limit) ? PARTIAL : NONE;
    }

    // How far along the eye-to-reticle ground segment do we have support?
    // Clip it against the convex patch, with a little lateral tolerance for
    // incomplete edges. Reject slivers and patches entirely off to one side.
    float support(FloatBuffer polygon, float sx, float sz, float tx, float tz) {
        if (!read(polygon) || squareMetres < .16f || !inset(0, 0, .12f, 20.f)) return -1;
        float start = 0, end = 1;
        for (int i = 0; i < count; i += 3) {
            float a = lines[i], b = lines[i+1];
            float offset = a*sx + b*sz - lines[i+2] + .55f;
            float slope = a*(tx-sx) + b*(tz-sz);
            if (Math.abs(slope) < 1e-6f) {
                if (offset < 0) return -1;
            } else if (slope > 0) {
                start = Math.max(start, -offset/slope);
            } else {
                end = Math.min(end, -offset/slope);
            }
            if (start > end) return -1;
        }
        return end;
    }

    // Bit i covers a whole arc. Check the intersection of its two endpoint
    // tangents as well as both endpoints so a clipped edge never reads as clear.
    int mappedArcs(float radius, float ux, float uz) {
        int bits = 0;
        float corner = 1.f / (float)(1 + Math.cos(2 * Math.PI / SEGMENTS));
        for (int i = 0; i < SEGMENTS; i++) {
            int j = (i + 1) % SEGMENTS;
            float ax = radius * (ux*COS[i] - uz*SIN[i]);
            float az = radius * (uz*COS[i] + ux*SIN[i]);
            float bx = radius * (ux*COS[j] - uz*SIN[j]);
            float bz = radius * (uz*COS[j] + ux*SIN[j]);
            if (contains(x+ax, z+az, 0) && contains(x+bx, z+bz, 0)
                    && contains(x+(ax+bx)*corner, z+(az+bz)*corner, 0)) bits |= 1 << i;
        }
        return bits;
    }

    /** Oriented feature fallback for tabletops before ARCore merges a plane.
     * Count distinct camera images, never render ticks. */
    static final class Evidence {
        private long first, last;
        private int samples;
        private float x, y, z;

        void clear() { samples = 0; }

        boolean observe(long now, float px, float py, float pz, float normalY) {
            return observe(now, px, py, pz, normalY, 1);
        }

        boolean observe(long now, float px, float py, float pz, float normalY, float range) {
            // Small changes of aim move a distant hit much farther across the floor.
            // Keep the original close-up limits and always constrain height tightly.
            float spread = Math.max(.12f, Math.min(.34f, range * .035f));
            float height = Math.max(.025f, Math.min(.045f, range * .005f));
            if (!(normalY >= .97f) || !Float.isFinite(px+py+pz)) {
                clear();
                return false;
            }
            if (samples == 0 || now < last || now - last > 180_000_000L ||
                    Math.abs(py-y) > height || (px-x)*(px-x)+(pz-z)*(pz-z) > spread*spread) {
                samples = 1;
                first = now;
                x = px;
                y = py;
                z = pz;
            } else if (now > last) {
                samples++;
            }
            last = now;
            return samples >= 3 && now - first >= 120_000_000L;
        }
    }
}
