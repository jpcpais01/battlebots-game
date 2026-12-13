package com.godot.game;

import com.google.ar.core.Pose;
import java.nio.ByteBuffer;
import java.util.Arrays;

public final class RoomLightTest {
    public static void main(String[] args) {
        RoomLight room = new RoomLight();
        room.start(true, true);
        room.reset();
        Pose worldToFloor = Pose.makeTranslation(4, 8, 24)
                .compose(Pose.makeRotation(0, .70710678f, 0, .70710678f));
        float[] sh = new float[27], out = new float[50];
        float[] direction = {0, 0, 1}, energy = {1, 2, 3};
        Arrays.fill(sh, 0, 3, 1);
        sh[6] = 1;
        sh[4] = -1;
        sh[11] = 1;
        room.pack(worldToFloor, direction, energy, sh, out);
        assert out[31] == 1 && Math.abs(1-out[32]) < .001 && Math.abs(out[34]) < .001;
        assert out[35] == 1 && out[37] == 3 && Math.abs(out[38] - .282095f) < .001;
        for (int i = 0; i < 9; i++)
            assert Math.abs(out[41+i] - (i%4 == 0 ? .325735f : 0)) < .001;
        energy[0] = Float.NaN;
        room.pack(worldToFloor, direction, energy, sh, out);
        assert out[31] == 0;
        ByteBuffer y = ByteBuffer.allocateDirect(30 * 10);
        y.position(3);
        for (int i = 0; i < 10; i++)
            for (int x = 0; x < 10; x++) y.put(3+i*30+x*2, (byte)150);
        y.put(3+7*30+10, (byte)255);
        y.put(3+5*30+6, (byte)0);
        assert Math.abs(RoomLight.luma(y, 30, 2, 10, 10, 5, 5) - 150/255f) < .001;
        assert RoomLight.luma(y, 30, 2, 10, 10, 8, 5) == -1;
        assert room.floor(new float[9])[0] == -1;
        // A diagonal sun stripe occupying under 20% of a tiled floor, viewed
        // through a rotated camera image. Top of display maps to sensor left.
        int w = 512;
        ByteBuffer plane = ByteBuffer.allocateDirect(w*w);
        for (int j = 0; j < w; j++) for (int i = 0; i < w; i++) {
            double x = (j-256)*12./w, z = (i-256)*12./w;
            boolean bright = Math.abs(.86*x+.51*z+.38) < .78;
            plane.put(j*w+i, (byte)((bright ? 219 : 97) - (i%32 == 1 ? 24 : 0)));
        }
        float[] field = room.project(new float[]{1/6f,0,0, 0,-1/6f,0, 0,0,1},
                new float[]{0,0, 0,w, w,0}, plane, w, 1, w, w);
        int n = RoomLight.N;
        assert field[n] > .95f && field[24*48+20] > .9f && field[24*48+30] < .1f;
        assert Math.abs(field[n+1]*.51f - field[n+2]*.86f) > .94f;
        float[] half = new float[n];
        for (int i = 0; i < n; i++) half[i] = i%48 < 24 ? .2f : .8f;
        field = room.resolve(half);
        assert field[n] > .99f && field[n+1] == 0 && field[n+2] == 0;
        Arrays.fill(half, .4f);
        half[1100] = 1.f;
        half[1102] = .02f;
        field = room.resolve(half);
        assert field[n] == 0 && field[1102] == 1;
        Arrays.fill(half, -1.f);
        assert room.resolve(half)[n] < 0;
        System.out.println("PASS rotated camera, narrow diagonal beam, single edge, isolated glare and invalid floor");
        System.out.println("PASS anchor-space HDR, invalid light, RGB gradients, missing frame and padded luma with outliers");
    }
}
