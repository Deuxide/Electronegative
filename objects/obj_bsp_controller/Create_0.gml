run_seed = random_range(10000, 99999);
current_floor = bsp_load_floor(run_seed);

if (current_floor == undefined) {
    show_debug_message("BSP: no connected floor for seed " + string(run_seed));
}
// bsp_debug_print(current_floor.data);   // optional: ASCII view in the output log

// Enemies on the new floor, placed away from the player start
if (current_floor != undefined) enemy_spawn_on_floor(obj_enemy, ENEMY_SPAWN_COUNT);
