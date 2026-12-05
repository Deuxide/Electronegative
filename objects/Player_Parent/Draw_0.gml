// Player draw: the sprite, with a white flash for a few frames after a hit
if (sprite_index != noone) {
    draw_self();
    if (hit_flash > 0) {
        // Additive pass brightens the sprite toward white, same as the enemy flash
        gpu_set_blendmode(bm_add);
        draw_sprite_ext(sprite_index, image_index, x, y, image_xscale, image_yscale, image_angle, c_white, 1);
        gpu_set_blendmode(bm_normal);
    }
}
