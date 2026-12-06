// Round flow. Phases: "cards", "intro", "spawning", "fight", "gameover"

if (fail_t > 0) fail_t--;

switch (phase) {
    case "cards":
        // Upgrade waves show the upgrade screen first (card_stage "upgrade"), then the element screen
        if (array_length(cards) == 0) {
            if (card_stage == "upgrade") cards = round_build_upgrade_cards();
            else if (!player_spawned) cards = round_build_start_cards();   // very first screen: H, O, F only
            else cards = round_build_element_cards();
        }

        hover = round_card_at(device_mouse_x_to_gui(0), device_mouse_y_to_gui(0), array_length(cards));

        if (hover >= 0 && mouse_check_button_pressed(mb_left)) {
            var _card = cards[hover];
            if (_card.type == "upgrade") {
                // Upgrade screen done: the element screen comes next, the wave does not start yet
                if (round_apply_upgrade(_card.key)) {
                    cards = [];
                    hover = -1;
                    card_stage = "element";
                }
            } else if (round_bond_card(_card.el[0])) {
                cards = [];
                hover = -1;

                // The player appears after the first pick
                if (!player_spawned) {
                    round_spawn_player();
                    player_spawned = true;
                }

                round_start_wave();
            } else {
                fail_t = ROUND_FAIL_T;   // no bond: the cards stay, pick again
            }
        }
        break;

    case "intro":
        timer--;
        if (timer <= 0) {
            phase = "spawning";
            timer = 0;   // the first chunk arrives right away
        }
        break;

    case "spawning":
        if (timer > 0) {
            timer--;
            break;
        }

        var _count = min(ROUND_CHUNK_SIZE, wave_size - spawned);
        spawned += round_spawn_chunk(Enemy_1, _count, round_enemy_hp(wave));

        if (spawned >= wave_size) {
            phase = "fight";
        } else {
            timer = round_chunk_time(wave);
        }
        break;

    case "fight":
        var _pl = instance_find(Player_Parent, 0);

        if (instance_exists(_pl) && _pl.hp <= 0) {
            instance_destroy(_pl);
            with (Chem_Sprayer) {
                sfx_spray_stop(id);
                sfx_emitter_free(id);
                instance_destroy();
            }
            phase = "gameover";
            break;
        }

        // Wave cleared: refill the player, grow the room on every ROUND_GROW_EVERY wave,
        // then back to the card screen
        if (instance_number(Enemy_Parent) == 0) {
            if (instance_exists(_pl)) {
                _pl.hp = _pl.hp_max;
                _pl.stamina = _pl.stamina_max;
                _pl.sprint_locked = false;
            }

            if (wave % ROUND_GROW_EVERY == 0) {
                round_grow_room();
                round_rebuild_floor();
                if (instance_exists(_pl)) round_move_player_to_start(_pl);
            }

            cards = [];
            hover = -1;
            card_stage = (wave % ROUND_UPGRADE_EVERY == 0) ? "upgrade" : "element";
            phase = "cards";
        }
        break;

    case "gameover":
        if (keyboard_check_pressed(vk_enter)) game_restart();
        break;
}
