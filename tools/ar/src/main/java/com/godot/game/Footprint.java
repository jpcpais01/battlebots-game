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
    float x, z;

    private boolean read(FloatBuffer polygon) {
        count = 0;
        int n = polygon.limit();
        if (n < 6 || (n & 1) != 0) return false;
        float area = 0;
        for (int i = 0, j = n - 2; i < n; j = i, i += 2)
            area += polygon.get(j) * polygon.get(i+1) - polygon.get(i) * polygon.get(j+1);
        if (!Float.isFinite(area) || Math.abs(area) < 1e-6f) return false;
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
            if (!(normalY >= .97f) || !Float.isFinite(px+py+pz)) {
                clear();
                return false;
            }
            if (samples == 0 || now < last || now - last > 180_000_000L ||
                    Math.abs(py-y) > .025f || (px-x)*(px-x)+(pz-z)*(pz-z) > .0144f) {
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
