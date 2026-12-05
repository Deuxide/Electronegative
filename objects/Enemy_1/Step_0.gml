// Enemy_1: melee. Walks up to the player, hits once, backs off, then comes back and hits again.
// Movement, effects, sensing and separation are all in Enemy_Parent.
event_inherited();

// Enemy_Parent destroys the enemy at 0 hp, so stop here
if (hp <= 0) exit;

var _p = instance_nearest(x, y, Player_Parent);

if (state == "chase") {
    // In reach: one hit, then back off
    if (_p != noone && point_distance(x, y, _p.x, _p.y) <= melee_range) {
        _p.take_hit(melee_dmg, x, y);
        state = "retreat";
        melee_retreat = melee_retreat_frames;
        melee_moving = enemy_pick_backoff(path, x, y, _p.x, _p.y,
            spd * personality.speed_mult * status_slow_mult(id),
            path_profile.allow_diagonal, melee_backoff);
    }
} else if (state == "retreat") {
    // The back-off ends when its path is walked, or when its time runs out.
    // If no route was found, the enemy simply stands still for the time.
    melee_retreat--;
    var _walked = melee_moving && path_speed == 0;
    if (melee_retreat <= 0 || _walked) {
        path_end();
        state = "chase";
        path_timer = 0;   // repath toward the player straight away
    }
}
