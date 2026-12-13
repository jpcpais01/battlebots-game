package com.godot.game;

import android.media.Image;
import com.google.ar.core.*;
import com.google.ar.core.exceptions.NotYetAvailableException;
import java.nio.ByteBuffer;
import java.util.Arrays;

/** Optional observations only. A missed estimate must never interrupt the pose stream. */
final class RoomLight {
    private final float[] tint = new float[4], axis = new float[3], rotated = new float[3];
    private final float[] pixels = new float[128], level = new float[64];
    private long last, lastFloor;
    private Frame current;
    private boolean hdr, readFloor;
    private int slowReads;
    private long retryAt;

    void start(boolean environmental, boolean fullQuality) {
        hdr = environmental;
        readFloor = fullQuality;
        reset();
    }

    void reset() {
        current = null;
        last = lastFloor = retryAt = 0;
        slowReads = 0;
    }

    void observe(Frame frame, Pose inverse, boolean locked, float[] out) {
        long now = frame.getTimestamp();
        current = locked && ready(now) ? frame : null;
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

    // Allow a cold camera buffer to recover. Repeated slow acquisitions
    // retire the optional probes until resume, without touching tracking.
    boolean ready(long now) {
        return readFloor && slowReads < 3 && now >= retryAt;
    }

    void cost(long now, long nanos) {
        if (nanos > 5_000_000L) {
            retryAt = now + 2_000_000_000L;
            slowReads++;
        } else {
            slowReads = Math.max(0, slowReads - 1);
        }
    }

    // Only on demand, after Godot projects the anchor floor with this frame's
    // calibrated camera. No RGB conversion, bitmap, GPU readback or retained image.
    float[] floor(float[] ndc) {
        Arrays.fill(level, -1);
        Frame frame = current;
        current = null;
        if (frame == null || ndc.length != pixels.length) return level;
        long start = System.nanoTime();
        try {
            if (lastFloor == frame.getTimestamp()) return level;
            lastFloor = frame.getTimestamp();
            frame.transformCoordinates2d(Coordinates2d.OPENGL_NORMALIZED_DEVICE_COORDINATES,
                    ndc, Coordinates2d.IMAGE_PIXELS, pixels);
            try (Image image = frame.acquireCameraImage()) {
                Image.Plane plane = image.getPlanes()[0];
                ByteBuffer y = plane.getBuffer();
                int w = image.getWidth(), h = image.getHeight();
                for (int i = 0; i < level.length; i++) {
                    if (Math.abs(ndc[i*2]) > .99f || Math.abs(ndc[i*2+1]) > .99f) continue;
                    level[i] = luma(y, plane.getRowStride(), plane.getPixelStride(), w, h,
                            (int)pixels[i*2], (int)pixels[i*2+1]);
                }
            }
        } catch (NotYetAvailableException ignored) {
            // Skip this observation instead of waiting for an image.
        } catch (RuntimeException | LinkageError ignored) {
            readFloor = false;
        } finally {
            cost(lastFloor, System.nanoTime() - start);
        }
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
