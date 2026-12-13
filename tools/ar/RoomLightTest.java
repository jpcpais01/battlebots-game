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
        assert room.floor(new float[128])[0] == -1;
        System.out.println("PASS anchor-space HDR, invalid light, RGB gradients, missing frame and padded luma with outliers");
    }
}
