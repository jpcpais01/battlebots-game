package com.godot.game;

import java.nio.FloatBuffer;

final class Footprint {
    // ARCore supplies a convex boundary in the plane's own x,z coordinates.
    // Require the whole fighting area to fit, even on a narrow or clipped table.
    static boolean fits(FloatBuffer polygon, float x, float z, float radius) {
        int n = polygon.limit();
        if (n < 6 || (n & 1) != 0 || !(radius > 0)) return false;
        int orientation = 0;
        for (int i = 0, j = n - 2; i < n; j = i, i += 2) {
            float ax = polygon.get(j), az = polygon.get(j + 1);
            float dx = polygon.get(i) - ax, dz = polygon.get(i + 1) - az;
            float length2 = dx * dx + dz * dz;
            if (length2 < 1e-10f) continue;
            float cross = dx * (z - az) - dz * (x - ax);
            int side = cross > 0 ? 1 : -1;
            if (orientation != 0 && side != orientation) return false;
            orientation = side;
            if (!(cross * cross >= radius * radius * length2)) return false;
        }
        return orientation != 0;
    }
}
