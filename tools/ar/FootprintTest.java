package com.godot.game;

import java.nio.FloatBuffer;

public class FootprintTest {
    public static void main(String[] args) {
        FloatBuffer table = FloatBuffer.wrap(new float[]{-.6f,-.35f,.6f,-.35f,.6f,.35f,-.6f,.35f});
        assert Footprint.fits(table, 0, 0, .225f);
        assert !Footprint.fits(table, 0, 0, .45f);
        assert !Footprint.fits(table, .45f, 0, .225f);
        assert !Footprint.fits(table, .85f, 0, .01f);
        FloatBuffer clipped = FloatBuffer.wrap(new float[]{0,2,2,0,0,-2,-2,0});
        assert Footprint.fits(clipped, 0, 0, 1.4f);
        assert !Footprint.fits(clipped, 0, 0, 1.5f);
        FloatBuffer ground = FloatBuffer.wrap(new float[]{3,2,3,-2,-3,-2,-3,2});
        assert Footprint.fits(ground, .25f, .4f, 1.5f);
        assert !Footprint.fits(FloatBuffer.allocate(4), 0, 0, .1f);
        System.out.println("PASS footprint boundary, table edges, winding, clipped and open ground");
    }
}
