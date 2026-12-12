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
        Footprint f = new Footprint();
        // 45 cm circle just off the edge is corrected without changing scale.
        assert f.locate(table, .42f, 0, .225f, .8f) == Footprint.FULL;
        assert Math.abs(f.x - .375f) < .001f;
        assert Footprint.fits(table, f.x, f.z, .225f);
        // A smaller measured patch is NOT a full fit. It still gives a target.
        assert f.locate(table, 0, 0, .45f, .85f) == Footprint.PARTIAL;
        int marks = f.mappedArcs(.45f, 1, 0);
        assert (marks & 1) != 0 && (marks & (1<<8)) == 0;
        assert f.mappedArcs(.45f, 0, 1) == Integer.rotateRight(marks, 8);
        assert f.locate(clipped, 0, 0, 1.5f, 2.4f) == Footprint.PARTIAL;
        assert f.locate(ground, .25f, .65f, 1.5f, 2.4f) == Footprint.FULL;
        assert Math.abs(f.z - .5f) < .001f;
        assert f.locate(table, 0, 0, 1.5f, 2.4f) == Footprint.PARTIAL;
        assert f.mappedArcs(1.5f, 1, 0) == 0;
        assert f.locate(table, -.9f, 0, .225f, .6f) == Footprint.NONE;
        assert f.locate(table, Float.NaN, 0, .225f, .6f) == Footprint.NONE;
        assert f.locate(FloatBuffer.wrap(new float[]{0,0,1,1,2,2}), 0,0,.225f,.6f) == Footprint.NONE;
        assert f.locate(FloatBuffer.wrap(new float[]{0,0,1,0,1,.03f,0,.03f}), .3f,.015f,.225f,.6f) == Footprint.NONE;
        assert f.support(table, 0,1,0,-8) > 0;
        assert f.support(table, 2,1,2,-8) < 0;
        assert f.support(table, 0,1,0,8) < 0;
        FloatBuffer thin = FloatBuffer.wrap(new float[]{-3,-.05f,3,-.05f,3,.05f,-3,.05f});
        assert f.support(thin, 0,1,0,-3) < 0;
        assert f.support(FloatBuffer.allocate(4), 0,1,0,-3) < 0;
        Footprint.Evidence e = new Footprint.Evidence();
        // One image delivered repeatedly, vertical surfaces, height jumps and
        // gaps in tracking cannot establish a level tabletop.
        for (int i = 0; i < 16; i++) assert !e.observe(0, 0, 0, 0, 1);
        assert !e.observe(130000000L, 0, 0, 0, 1);
        assert !e.observe(160000000L, 0, 0, 0, .3f);
        assert !e.observe(200000000L, 0, 0, 0, 1);
        assert !e.observe(260000000L, 0, .011f, 0, .98f);
        assert e.observe(330000000L, .02f, .012f, 0, 1);
        assert !e.observe(340000000L, .02f, .45f, 0, 1);
        assert !e.observe(370000000L, .02f, .46f, 0, 1);
        assert !e.observe(690000000L, .02f, .46f, 0, 1);
        assert !e.observe(720000000L, .52f, .46f, 0, 1);
        e.clear();
        assert !e.observe(780000000L, .52f, .46f, 0, 1);
        e.clear();
        assert !e.observe(0, 0,0,-8,1,8);
        assert !e.observe(60_000_000L, .16f,.02f,-8,1,8);
        assert e.observe(130_000_000L, .2f,.03f,-8,1,8);
        assert !e.observe(160_000_000L, .18f,.12f,-8,1,8);
        System.out.println("PASS recentering, true-scale partial placement, rotated guide and feature stability");
        System.out.println("PASS footprint boundary, table edges, winding, clipped and open ground");
    }
}
