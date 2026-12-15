package com.godot.game;

import androidx.core.content.FileProvider;

// Separate authority and path policy from Godot's file-sharing provider.
public final class UpdateProvider extends FileProvider {}
