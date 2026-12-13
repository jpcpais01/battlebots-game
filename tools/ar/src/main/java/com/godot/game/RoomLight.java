package com.godot.game;

import android.media.Image;
import com.google.ar.core.*;
import com.google.ar.core.exceptions.NotYetAvailableException;
import java.nio.ByteBuffer;
import java.util.Arrays;

/** Optional observations only. A missed estimate must never interrupt the pose stream. */
final class RoomLight {
    private final float[] tint = new float[4], axis = new float[3], rotated = new float[3];
    private long last, lastFloor;
    private Frame current;
    private boolean hdr, readFloor;

    void start(boolean environmental, boolean fullQuality) {
        hdr = environmental;
        readFloor = fullQuality;
        reset();
    }

    void reset() {
        current = null;
        last = lastFloor = 0;
    }

    void observe(Frame frame, Pose inverse, boolean locked, float[] out) {
        long now = frame.getTimestamp();
        current = locked && readFloor ? frame : null;
        // Hold the most recent measurement between camera images.
        if (locked && last != 0 && now >= last && now - last < 100_000_000L) return;
        last = now;
        out[31] = 0;
        out[10] = out[11] = out[12] = 1;
        try {
            LightEstimate light = frame.getLightEstimate();
            if (light.getState() != LightEstimate.State.VALID) return;
            if (hdr) {
                pack(inverse, light.getEnvironmentalHdrMainLightDirection(),
                        light.getEnvironmentalHdrMainLightIntensity(),
                        light.getEnvironmentalHdrAmbientSphericalHarmonics(), out);
            } else {
                light.getColorCorrection(tint, 0);
                for (int i = 0; i < 3; i++)
                    out[10+i] = Math.max(.6f, Math.min(1.35f, tint[i] * tint[3] / .466f));
            }
        } catch (RuntimeException | LinkageError ignored) {
            // Light estimates can lapse independently of camera tracking.
        }
    }

    void pack(Pose inverse, float[] direction, float[] energy, float[] sh, float[] out) {
        out[31] = 0;
        // Directions use the anchor rotation only. The first four real SH
        // terms provide an RGB mean and one directional gradient per channel.
        inverse.rotateVector(direction, 0, out, 32);
        for (int c = 0; c < 3; c++) {
            out[35+c] = Math.max(0, energy[c]);
            out[38+c] = .282095f * Math.max(0, sh[c]);
            axis[0] = -.325735f * sh[9+c];
            axis[1] = -.325735f * sh[3+c];
            axis[2] =  .325735f * sh[6+c];
            inverse.rotateVector(axis, 0, rotated, 0);
            for (int j = 0; j < 3; j++) out[41+j*3+c] = rotated[j];
        }
        for (int i = 32; i < 50; i++) if (!Float.isFinite(out[i])) return;
        if (out[38] + out[39] + out[40] > .00001f) out[31] = 1;
    }

    // One planar homography for the whole grid, in the same anchor frame as the bots.
    // The three samples below include the camera crop and display rotation.
    private static final float[] CORNERS = {-1, 1, 1, 1, -1, -1};
    private final float[] pixels = new float[6];
    static final int SIDE = 48, N = SIDE*SIDE;
    private final float[] raw = new float[N], sorted = new float[N];
    // Visibility per texel followed by contrast and an unsigned beam axis with confidence.
    private final float[] level = new float[N+3];

    float[] floor(float[] plane) {
        Arrays.fill(level, -1);
        Frame frame = current;
        current = null;
        if (frame == null || plane.length != 9 || lastFloor == frame.getTimestamp()) return level;
        lastFloor = frame.getTimestamp();
        try {
            frame.transformCoordinates2d(Coordinates2d.OPENGL_NORMALIZED_DEVICE_COORDINATES,
                    CORNERS, Coordinates2d.IMAGE_PIXELS, pixels);
            try (Image image = frame.acquireCameraImage()) {
                Image.Plane y = image.getPlanes()[0];
                return project(plane, pixels, y.getBuffer(), y.getRowStride(), y.getPixelStride(),
                        image.getWidth(), image.getHeight());
            }
        } catch (NotYetAvailableException ignored) {
            // Skip this observation instead of waiting for an image.
        } catch (RuntimeException | LinkageError ignored) {
            readFloor = false;
        }
        return level;
    }

    float[] project(float[] p, float[] uv, ByteBuffer image, int stride, int pixel, int w, int h) {
        Arrays.fill(raw, -1);
        for (int j = 0; j < SIDE; j++) {
            float z = (j - 23.5f)*.25f;
            for (int i = 0; i < SIDE; i++) {
                float x = (i - 23.5f)*.25f;
                float depth = x*p[2] + z*p[5] + p[8];
                if (depth <= .001f) continue;
                float u = .5f + .5f*(x*p[0] + z*p[3] + p[6])/depth;
                float v = .5f - .5f*(x*p[1] + z*p[4] + p[7])/depth;
                if (u < .005f || v < .005f || u > .995f || v > .995f) continue;
                int col = (int)(uv[0] + u*(uv[2]-uv[0]) + v*(uv[4]-uv[0]));
                int row = (int)(uv[1] + u*(uv[3]-uv[1]) + v*(uv[5]-uv[1]));
                raw[j*SIDE+i] = luma(image, stride, pixel, w, h, col, row);
            }
        }
        return resolve(raw);
    }

    private static float smooth(float a, float b, float v) {
        float t = Math.min(1, Math.max(0, (v-a)/(b-a)));
        return t*t*(3-2*t);
    }

    float[] resolve(float[] values) {
        int count = 0;
        // A trimmed cross suppresses grout lines, reflections and small dark objects.
        // Do this in floor coordinates to preserve an actual edge while orbiting.
        for (int i = 0; i < N; i++) {
            float v = level[i] = values[i];
            if (v < 0) continue;
            float lo = v, hi = v, total = v;
            int k = 1;
            for (int d = 0; d < 4; d++) {
                int n = i + (d == 0 ? -1 : d == 1 ? 1 : d == 2 ? -SIDE : SIDE);
                if (n < 0 || n >= N || Math.abs(n%SIDE - i%SIDE) > 1 || values[n] < 0) continue;
                float f = values[n];
                lo = Math.min(lo, f);
                hi = Math.max(hi, f);
                total += f;
                k++;
            }
            if (k >= 3) level[i] = (total-lo-hi)/(k-2);
            sorted[count++] = level[i];
        }
        level[N] = -1;
        level[N+1] = level[N+2] = 0;
        if (count < 48) return level;
        Arrays.sort(sorted, 0, count);
        float shade = sorted[count*15/100], sun = sorted[count*95/100];
        float span = Math.max(.001f, sun-shade);
        float contrast = smooth(.105f, .32f, span)*smooth(.18f,.48f,span/(sun+.03f));
        level[N] = contrast;
        // Fit a major axis only to long, narrow bright regions with shade on BOTH
        // sides. A single wall, a uniform floor or scattered glints give no bearing.
        double x = 0, z = 0, xx = 0, xz = 0, zz = 0;
        int bright = 0;
        for (int i = 0; i < N; i++) {
            if (level[i] < 0) continue;
            float f = smooth(.20f, .80f, (level[i]-shade)/span);
            level[i] = 1 - .96f*contrast*(1-f);
            if (f < .72f) continue;
            int a = i%SIDE, b = i/SIDE;
            x += a; z += b; xx += a*a; xz += a*b; zz += b*b;
            bright++;
        }
        if (contrast < .4f || bright < 28 || bright > count*.44f) return level;
        x /= bright; z /= bright;
        xx = xx/bright-x*x; xz = xz/bright-x*z; zz = zz/bright-z*z;
        double gap = Math.hypot(xx-zz, 2*xz);
        double major = .5*(xx+zz+gap), minor = .5*(xx+zz-gap);
        if (major < 18 || major < 6*minor) return level;
        double angle = .5*Math.atan2(2*xz, xx-zz);
        double dx = Math.cos(angle), dz = Math.sin(angle);
        int left = 0, right = 0;
        for (int i = 0; i < N; i++) {
            if (level[i] < 0 || level[i] > .65f) continue;
            double offset = (i/SIDE-z)*dx - (i%SIDE-x)*dz;
            if (offset > 1) left++;
            if (offset < -1) right++;
        }
        float weight = smooth(.04f, .16f, (float)Math.min(left,right)/count)
                * smooth(6, 19, (float)(major/(minor+.1))) * contrast;
        level[N+1] = (float)dx*weight;
        level[N+2] = (float)dz*weight;
        return level;
    }

    static float luma(ByteBuffer y, int stride, int pixel, int w, int h, int x, int row) {
        if (x < 2 || row < 2 || x >= w-2 || row >= h-2) return -1;
        int p = y.position() + row*stride + x*pixel;
        // Trim the lightest and darkest taps to reject glints and fine texture.
        int sum = 0, low = 255, high = 0;
        for (int i = -2; i <= 2; i++) {
            int v = y.get(p + (Math.abs(i) == 2 ? i*stride : i*pixel*2)) & 255;
            sum += v;
            low = Math.min(low, v);
            high = Math.max(high, v);
        }
        return (sum - low - high) / 765f;
    }
}
