event_inherited();   // Weapon_Parent step: cooldown, reload, firing

sfx_spray_tick(id);  // stops the spray loop once shots stop

// Reload animation (sprite frames, 0-based):
//   intro : frames 2 to 6   (image_index 1 to 5), plays once
//   hold  : stays on frame 6 (image_index 5) until the end of the reload is near
//   outro : frames 6 to 11  (image_index 5 to 10), plays once
//   reset : back to frame 1 (image_index 0), image_speed 0
image_speed = 0;

if (reloading && anim_phase == "idle") {
    anim_phase = "intro";
    image_index = 1;
}

switch (anim_phase) {
    case "intro":
        image_index += anim_step;
        if (image_index >= 5) {
            image_index = 5;
            anim_phase = "hold";
        }
        break;

    case "hold":
        image_index = 6;
        if (reload_timer <= anim_outro_at) {
            anim_phase = "outro";
        }
        break;

    case "outro":
        image_index += anim_step;
        if (image_index >= 10) {
            image_index = 0;
            anim_phase = "idle";
        }
        break;
}