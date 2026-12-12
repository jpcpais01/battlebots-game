package com.godot.game;

import org.godotengine.godot.GodotActivity;

public final class GodotApp extends GodotActivity {
    @Override public void onResume() {
        super.onResume();
        if (getGodot() != null) getGodot().enableImmersiveMode(true, true);
    }
}
