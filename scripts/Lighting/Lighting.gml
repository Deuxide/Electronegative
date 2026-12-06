// =====================================================================
// Lighting.gml : realtime 2D lighting. Dark unless something lights it.
//
// Same method as FrontRoom's light pass (o_setup, Draw_0):
//   1. Every wall edge becomes a shadow volume pushed away from each light.
//      Drawing them black onto a white buffer gives that light's occlusion
//      map (shd_lt_occ).
//   2. Each light adds a soft falloff, optionally a cone, multiplied by its
//      occlusion map (shd_lt_falloff).
//   3. Glows (fluorescent gas, ignited gas, burning enemies) add into a
//      separate emissive buffer with no shadows, so they show in the dark.
//   4. Composite (shd_lt_composite): scene * light + emissive, edge lighting
//      on wall outlines, and bloom from the bright parts.
//
// Frame order is light_system_draw(). It runs from obj_light_system's Draw
// event at depth -16000: after the world, before the GUI.
// Buffers map world space to pixels as (p - camera) * scale, see light_matrix().
// =====================================================================

#macro LIGHT_AMBIENT          0.05       // brightness of unlit areas (0 = pitch dark)
#macro LIGHT_BUFFER_SCALE     0.5     // light and occlusion buffers, fraction of the window size
#macro LIGHT_BLOOM_SCALE      0.25    // bloom buffers, fraction of the window size
#macro LIGHT_SHADOW_REACH     2000    // how far shadow volumes reach, world px
#macro LIGHT_PENUMBRA         0.06    // penumbra width as a fraction of the distance from the wall (0 = hard)
#macro LIGHT_AO_RADIUS        4      // ambient occlusion spread, world px
#macro LIGHT_AO_STRENGTH      0.8     // how far lit floor darkens next to walls (0 = off)
#macro LIGHT_MAX_SHADOWED     9999999999999      // shadowed lights per frame (each costs one occlusion pass)
#macro LIGHT_BLOOM_THRESHOLD  0.6     // lit brightness above this blooms
#macro LIGHT_BLOOM_STRENGTH   0.8
#macro LIGHT_MAX_BRIGHTNESS   0.8     // 1 = full sprite colour at the brightest spot, lower = never fully lit

// Player: torch (a cone that points at the mouse) and a small halo
#macro LIGHT_TORCH_RADIUS     200     // world px
#macro LIGHT_TORCH_SOFT       100      // distance where the light has dropped to half
#macro LIGHT_TORCH_FOV        90      // degrees
#macro LIGHT_TORCH_STR        1.0
#macro LIGHT_HALO_RADIUS      34
#macro LIGHT_HALO_SOFT        12
#macro LIGHT_HALO_STR         0.5

// Burning enemies: an orange light that casts shadows, plus a glow on the enemy
#macro LIGHT_FIRE_RADIUS      48
#macro LIGHT_FIRE_SOFT        16
#macro LIGHT_FIRE_STR         0.9
#macro LIGHT_FIRE_GLOW_RADIUS 14
#macro LIGHT_FIRE_GLOW_STR    1.2

// Gas glow: one per gas particle, no shadows
#macro LIGHT_GLOW_STR         0.05    // fluorescent gas: intensity per particle, before fade
#macro LIGHT_LIT_GLOW_STR     0.12    // ignited gas: intensity per particle, before fade
#macro LIGHT_LIT_GLOW_MULT    5     // ignited gas: glow radius = particle size x this
#macro LIGHT_GLOW_MAX_RADIUS  48      // world px, cap on any gas glow radius


// ---------------------------------------------------------------------
// Light records
// A light is a struct: x, y, radius (cut-off), soft (falloff distance),
// r/g/b (already multiplied by intensity), dir and fov (cone, 360 = none),
// shadow (true = cast shadows from walls).
// ---------------------------------------------------------------------
function light_make(_x, _y, _radius, _soft, _r, _g, _b, _intensity, _dir, _fov, _shadow) {
    return {
        x: _x,
        y: _y,
        radius: _radius,
        soft: max(1, _soft),
        r: _r * _intensity,
        g: _g * _intensity,
        b: _b * _intensity,
        dir: _dir,
        fov: _fov,
        shadow: _shadow
    };
}


// ---------------------------------------------------------------------
// Setup
// ---------------------------------------------------------------------
function light_system_init() {
    if (variable_global_exists("lt_ready") && global.lt_ready) return;

    vertex_format_begin();
    vertex_format_add_position_3d();
    vertex_format_add_colour();
    global.lt_vf_occ = vertex_format_end();

    vertex_format_begin();
    vertex_format_add_position();
    vertex_format_add_colour();
    global.lt_vf_fill = vertex_format_end();

    global.lt_u = {
        fo_reach:    shader_get_uniform(shd_lt_falloff, "u_reach"),
        fo_pen:      shader_get_uniform(shd_lt_falloff, "u_pen"),
        fo_lpos:     shader_get_uniform(shd_lt_falloff, "u_lpos"),
        fo_soft:     shader_get_uniform(shd_lt_falloff, "u_soft"),
        fo_radius:   shader_get_uniform(shd_lt_falloff, "u_radius"),
        fo_color:    shader_get_uniform(shd_lt_falloff, "u_color"),
        fo_dir:      shader_get_uniform(shd_lt_falloff, "u_dir"),
        fo_fov:      shader_get_uniform(shd_lt_falloff, "u_fov"),
        fo_occ_on:   shader_get_uniform(shd_lt_falloff, "u_occ_on"),
        fo_cam:      shader_get_uniform(shd_lt_falloff, "u_cam"),
        fo_camsize:  shader_get_uniform(shd_lt_falloff, "u_camsize"),
        fo_occ:      shader_get_sampler_index(shd_lt_falloff, "u_occ"),

        occ_lpos:    shader_get_uniform(shd_lt_occ, "u_lpos"),
        occ_reach:   shader_get_uniform(shd_lt_occ, "u_reach"),

        br_threshold: shader_get_uniform(shd_lt_bright, "u_threshold"),
        br_light:     shader_get_sampler_index(shd_lt_bright, "u_light"),
        br_emit:      shader_get_sampler_index(shd_lt_bright, "u_emit"),

        blur_dir:    shader_get_uniform(shd_lt_blur, "u_dir"),

        cp_light:     shader_get_sampler_index(shd_lt_composite, "u_light"),
        cp_emit:      shader_get_sampler_index(shd_lt_composite, "u_emit"),
        cp_bloom:     shader_get_sampler_index(shd_lt_composite, "u_bloom"),
        cp_bloom_str: shader_get_uniform(shd_lt_composite, "u_bloom_str"),
        cp_light_max: shader_get_uniform(shd_lt_composite, "u_light_max")
		
    };

    global.lt_vb_occ = undefined;     // shadow volumes of all walls
    global.lt_vb_fill = undefined;    // solid wall rectangles, for the wall mask
    global.lt_wall_key = -1;

    global.lt_light = -1;
    global.lt_emit = -1;
    global.lt_occ = -1;
    global.lt_occ_tmp = -1;
    global.lt_wall = -1;
    global.lt_ao = -1;
    global.lt_final = -1;
    global.lt_bloom_a = -1;
    global.lt_bloom_b = -1;

    global.lt_w = 1;
    global.lt_h = 1;
    global.lt_bw = 1;
    global.lt_bh = 1;
    global.lt_full_w = 1;
    global.lt_full_h = 1;

    global.lt_view = { x: 0, y: 0, w: 1, h: 1 };
    global.lt_tmp = light_make(0, 0, 1, 1, 0, 0, 0, 1, 0, 360, false);

    global.light_list = [];
    global.light_glow = [];
    global.light_active = false;
    global.lt_ready = true;
}

// Creates the lighting object if the room doesn't have one yet.
// It goes on its own layer at the lowest depth, so its Draw runs after every
// other layer (Background 200, Managers 100, Objects 0). Lower depth draws later.
function light_system_ensure() {
    if (!instance_exists(obj_ao_overlay)) instance_create_layer(0, 0, BSP_LAYER, obj_ao_overlay);
    if (instance_exists(obj_light_system)) return;

    var _layer = layer_get_id("Lighting");
    if (_layer == -1) {
        _layer = layer_create(-100000, "Lighting");
    }
    instance_create_layer(0, 0, _layer, obj_light_system);
}

// Creates the render buffers, sized from the window. Safe to call every frame.
function light_surfaces_ensure() {
    var _fw = surface_get_width(application_surface);
    var _fh = surface_get_height(application_surface);
    var _lw = max(1, floor(_fw * LIGHT_BUFFER_SCALE));
    var _lh = max(1, floor(_fh * LIGHT_BUFFER_SCALE));
    var _bw = max(1, floor(_fw * LIGHT_BLOOM_SCALE));
    var _bh = max(1, floor(_fh * LIGHT_BLOOM_SCALE));

    global.lt_full_w = _fw;
    global.lt_full_h = _fh;
    global.lt_w = _lw;
    global.lt_h = _lh;
    global.lt_bw = _bw;
    global.lt_bh = _bh;

    if (!surface_exists(global.lt_light))   global.lt_light   = surface_create(_lw, _lh);
    if (!surface_exists(global.lt_emit))    global.lt_emit    = surface_create(_lw, _lh);
    if (!surface_exists(global.lt_occ))     global.lt_occ     = surface_create(_lw, _lh);
    if (!surface_exists(global.lt_occ_tmp)) global.lt_occ_tmp = surface_create(_lw, _lh);
    if (!surface_exists(global.lt_wall))    global.lt_wall    = surface_create(_lw, _lh);
    if (!surface_exists(global.lt_ao))      global.lt_ao      = surface_create(_lw, _lh);
    if (!surface_exists(global.lt_final))   global.lt_final   = surface_create(_fw, _fh);
    if (!surface_exists(global.lt_bloom_a)) global.lt_bloom_a = surface_create(_bw, _bh);
    if (!surface_exists(global.lt_bloom_b)) global.lt_bloom_b = surface_create(_bw, _bh);
}

function light_system_free() {
    if (!variable_global_exists("lt_ready")) return;

    if (surface_exists(global.lt_light))   surface_free(global.lt_light);
    if (surface_exists(global.lt_emit))    surface_free(global.lt_emit);
    if (surface_exists(global.lt_occ))     surface_free(global.lt_occ);
    if (surface_exists(global.lt_occ_tmp)) surface_free(global.lt_occ_tmp);
    if (surface_exists(global.lt_wall))    surface_free(global.lt_wall);
    if (surface_exists(global.lt_ao))      surface_free(global.lt_ao);
    if (surface_exists(global.lt_final))   surface_free(global.lt_final);
    if (surface_exists(global.lt_bloom_a)) surface_free(global.lt_bloom_a);
    if (surface_exists(global.lt_bloom_b)) surface_free(global.lt_bloom_b);

    if (global.lt_vb_occ != undefined)  vertex_delete_buffer(global.lt_vb_occ);
    if (global.lt_vb_fill != undefined) vertex_delete_buffer(global.lt_vb_fill);
    global.lt_vb_occ = undefined;
    global.lt_vb_fill = undefined;
    global.lt_wall_key = -1;

    global.lt_ready = false;
    global.light_active = false;
}


// ---------------------------------------------------------------------
// Walls: shadow volumes and the wall mask
// ---------------------------------------------------------------------


function light_wall_list() {
    var _list = [];
    var _types = [obj_bsp_wall, obj_bsp_wall_h];
    for (var t = 0; t < array_length(_types); t++) {
        var _n = instance_number(_types[t]);
        for (var i = 0; i < _n; i++) {
            array_push(_list, instance_find(_types[t], i));
        }
    }
    return _list;
}

// Rebuilds the wall buffers when the set of wall instances changes.
// Walls are stretched rectangles, so their bounding boxes are the shape.
// Visual rectangle of a wall in world px, from its position, origin and scale.
// Walls are axis-aligned, so image_angle is ignored.
function light_wall_rect(_w) {
    var _spr = _w.sprite_index;
    var _l = _w.x - sprite_get_xoffset(_spr) * _w.image_xscale;
    var _t = _w.y - sprite_get_yoffset(_spr) * _w.image_yscale;
    return {
        x1: _l,
        y1: _t,
        x2: _l + sprite_get_width(_spr) * _w.image_xscale,
        y2: _t + sprite_get_height(_spr) * _w.image_yscale
    };
}

function light_refresh_walls() {
    var _walls = light_wall_list();
    var _key = array_length(_walls);
    for (var i = 0; i < array_length(_walls); i++) {
        var _r = light_wall_rect(_walls[i]);
        _key = (_key * 31 + round(_r.x1) * 7 + round(_r.y1) * 13 + round(_r.x2) * 17 + round(_r.y2) * 19) mod 1000003;
    }

    if (_key == global.lt_wall_key) return;
    global.lt_wall_key = _key;
    light_rebuild_walls();
}

function light_rebuild_walls() {
    if (global.lt_vb_occ != undefined)  vertex_delete_buffer(global.lt_vb_occ);
    if (global.lt_vb_fill != undefined) vertex_delete_buffer(global.lt_vb_fill);

    global.lt_vb_occ = vertex_create_buffer();
    global.lt_vb_fill = vertex_create_buffer();

    vertex_begin(global.lt_vb_occ, global.lt_vf_occ);
    vertex_begin(global.lt_vb_fill, global.lt_vf_fill);

    var _walls = light_wall_list();
    var _rects = [];
    for (var i = 0; i < array_length(_walls); i++) {
        array_push(_rects, light_wall_rect(_walls[i]));
    }
    for (var k = 0; k < array_length(_rects); k++) {
        light_add_wall_rect(_rects, k);
    }

    vertex_end(global.lt_vb_occ);
    vertex_end(global.lt_vb_fill);

    if (vertex_get_number(global.lt_vb_occ) > 0)  vertex_freeze(global.lt_vb_occ);
    if (vertex_get_number(global.lt_vb_fill) > 0) vertex_freeze(global.lt_vb_fill);
}

// One rectangle: four shadow edges, and two triangles for the wall mask.
// A wall's four edges cast shadow. Edges that face the light are dropped in the shader.
// Edges that touch another wall are flagged here, so joined walls never shadow each other.
function light_add_wall_rect(_rects, _i) {
    var _r = _rects[_i];
    var _x1 = _r.x1;
    var _y1 = _r.y1;
    var _x2 = _r.x2;
    var _y2 = _r.y2;

    light_occ_edge(_rects, _i, _x1, _y1, _x2, _y1,  0, -1);   // top
    light_occ_edge(_rects, _i, _x2, _y1, _x2, _y2,  1,  0);   // right
    light_occ_edge(_rects, _i, _x2, _y2, _x1, _y2,  0,  1);   // bottom
    light_occ_edge(_rects, _i, _x1, _y2, _x1, _y1, -1,  0);   // left

    var _vb = global.lt_vb_fill;
    light_fill_vertex(_vb, _x1, _y1);
    light_fill_vertex(_vb, _x2, _y1);
    light_fill_vertex(_vb, _x2, _y2);
    light_fill_vertex(_vb, _x1, _y1);
    light_fill_vertex(_vb, _x2, _y2);
    light_fill_vertex(_vb, _x1, _y2);
}

function light_occ_edge(_rects, _i, _ax, _ay, _bx, _by, _nx, _ny) {
    var _skip = light_edge_touched(_rects, _i, _ax, _ay, _bx, _by, _nx, _ny);
    light_occ_quad(_ax, _ay, _bx, _by, _nx, _ny, _skip);
}

// True when another wall sits right against this edge, on its outer side.
function light_edge_touched(_rects, _i, _ax, _ay, _bx, _by, _nx, _ny) {
    var _tol = 0.5;
    var _lo;
    var _hi;
    var _o;
    var _touch;
    var _n = array_length(_rects);

    for (var j = 0; j < _n; j++) {
        if (j == _i) continue;
        _o = _rects[j];

        if (_nx != 0) {
            _lo = min(_ay, _by);
            _hi = max(_ay, _by);
            _touch = (_nx > 0) ? (abs(_o.x1 - _ax) < _tol) : (abs(_o.x2 - _ax) < _tol);
            if (_touch && _o.y1 < _hi - _tol && _o.y2 > _lo + _tol) return true;
        } else {
            _lo = min(_ax, _bx);
            _hi = max(_ax, _bx);
            _touch = (_ny > 0) ? (abs(_o.y1 - _ay) < _tol) : (abs(_o.y2 - _ay) < _tol);
            if (_touch && _o.x1 < _hi - _tol && _o.x2 > _lo + _tol) return true;
        }
    }
    return false;
}

// One edge as a quad: the edge at z = 0 and the edge pushed out at z = 1.
// The outward normal (r, g) and the skip flag (b) travel in the colour; shd_lt_occ reads them.
function light_occ_quad(_ax, _ay, _bx, _by, _nx, _ny, _skip) {
    var _vb = global.lt_vb_occ;
    var _c = make_colour_rgb(light_occ_enc(_nx), light_occ_enc(_ny), _skip ? 255 : 0);
    light_occ_vertex(_vb, _ax, _ay, 0, _c);
    light_occ_vertex(_vb, _ax, _ay, 1, _c);
    light_occ_vertex(_vb, _bx, _by, 0, _c);
    light_occ_vertex(_vb, _ax, _ay, 1, _c);
    light_occ_vertex(_vb, _bx, _by, 0, _c);
    light_occ_vertex(_vb, _bx, _by, 1, _c);
}

function light_occ_vertex(_vb, _x, _y, _z, _c) {
    vertex_position_3d(_vb, _x, _y, _z);
    vertex_colour(_vb, _c, 1);
}

// Normal component -1, 0 or 1 to a colour byte: 0, 128 or 255
function light_occ_enc(_n) {
    return (_n > 0.5) ? 255 : ((_n < -0.5) ? 0 : 128);
}

function light_fill_vertex(_vb, _x, _y) {
    vertex_position(_vb, _x, _y);
    vertex_colour(_vb, make_colour_rgb(255, 0, 0), 1);   // red 1 = lit, green 0 = no penumbra
}


// ---------------------------------------------------------------------
// Gathering lights (Step)
// ---------------------------------------------------------------------
function light_system_update() {
    light_system_init();
    light_refresh_walls();

    global.light_list = [];
    global.light_glow = [];
    global.light_active = instance_exists(Player_Parent);

    // No player (card screen, between rounds): the scene is drawn normally
    if (!global.light_active) return;

    // Player: a torch that points at the mouse, and a small halo around the player
    var _pl = instance_find(Player_Parent, 0);
    var _aim = point_direction(_pl.x, _pl.y, mouse_x, mouse_y);

    array_push(global.light_list, light_make(_pl.x, _pl.y,
        LIGHT_TORCH_RADIUS, LIGHT_TORCH_SOFT, 1.0, 0.96, 0.86, LIGHT_TORCH_STR,
        _aim, LIGHT_TORCH_FOV, true));

    array_push(global.light_list, light_make(_pl.x, _pl.y,
        LIGHT_HALO_RADIUS, LIGHT_HALO_SOFT, 0.85, 0.92, 1.0, LIGHT_HALO_STR,
        0, 360, true));

    // Burning enemies: an orange light, and a glow on the enemy
    var _n = instance_number(Enemy_Parent);
    for (var i = 0; i < _n; i++) {
        var _e = instance_find(Enemy_Parent, i);
        if (status_has(_e, "burn")) light_gather_enemy(_e);
    }
}

function light_gather_enemy(_e) {
    var _pulse = 0.85 + 0.15 * sin(current_time / 120 + _e.x * 0.05);

    // Glow takes the colour of the spray that set it alight; orange if unknown
    var _c = variable_instance_exists(_e, "burn_tint") ? _e.burn_tint : make_colour_rgb(255, 115, 30);
    var _r = color_get_red(_c) / 255;
    var _g = color_get_green(_c) / 255;
    var _b = color_get_blue(_c) / 255;
    var _m = max(_r, _g, _b, 0.001);
    _r /= _m;
    _g /= _m;
    _b /= _m;

    array_push(global.light_list, light_make(_e.x, _e.y,
        LIGHT_FIRE_RADIUS, LIGHT_FIRE_SOFT, _r, _g, _b, LIGHT_FIRE_STR * _pulse,
        0, 360, true));

    array_push(global.light_glow, light_make(_e.x, _e.y,
        LIGHT_FIRE_GLOW_RADIUS, LIGHT_FIRE_GLOW_RADIUS * 0.5, _r, _g, _b, LIGHT_FIRE_GLOW_STR * _pulse,
        0, 360, false));
}


// ---------------------------------------------------------------------
// Drawing (Draw)
// ---------------------------------------------------------------------

// World -> buffer pixels, for a buffer that shows the whole view at scale _s.
function light_matrix(_s) {
    var _v = global.lt_view;
    return matrix_build(-_v.x * _s, -_v.y * _s, 0, 0, 0, 0, _s, _s, 1);
}

// Sets the falloff shader's uniforms for one light. The shader must be active.
function light_bind(_l, _occ_on) {
    var _u = global.lt_u;
    var _v = global.lt_view;

    shader_set_uniform_f(_u.fo_lpos, _l.x, _l.y);
    shader_set_uniform_f(_u.fo_soft, _l.soft);
    shader_set_uniform_f(_u.fo_radius, _l.radius);
    shader_set_uniform_f(_u.fo_color, _l.r, _l.g, _l.b);
    shader_set_uniform_f(_u.fo_dir, _l.dir);
    shader_set_uniform_f(_u.fo_fov, _l.fov);
    shader_set_uniform_f(_u.fo_occ_on, _occ_on);
    shader_set_uniform_f(_u.fo_reach, LIGHT_SHADOW_REACH);
    shader_set_uniform_f(_u.fo_pen, LIGHT_PENUMBRA);
    shader_set_uniform_f(_u.fo_cam, _v.x, _v.y);
    shader_set_uniform_f(_u.fo_camsize, _v.w, _v.h);
    texture_set_stage(_u.fo_occ, surface_get_texture(global.lt_occ));
}

// A square that covers a light's radius, in world space.
function light_draw_quad(_x, _y, _r) {
    draw_primitive_begin(pr_trianglefan);
    draw_vertex(_x - _r, _y - _r);
    draw_vertex(_x + _r, _y - _r);
    draw_vertex(_x + _r, _y + _r);
    draw_vertex(_x - _r, _y + _r);
    draw_primitive_end();
}

function light_submit(_vb) {
    if (vertex_get_number(_vb) > 0) vertex_submit(_vb, pr_trianglelist, -1);
}

function light_visible(_l) {
    var _v = global.lt_view;
    return (_l.x + _l.radius > _v.x) && (_l.x - _l.radius < _v.x + _v.w)
        && (_l.y + _l.radius > _v.y) && (_l.y - _l.radius < _v.y + _v.h);
}

// Entry point, from obj_light_system Draw.
function light_system_draw() {
    if (!global.light_active) exit;
    if (!variable_global_exists("lt_ready") || !global.lt_ready) exit;

    light_surfaces_ensure();

    var _cam = view_camera[0];
    global.lt_view = {
        x: camera_get_view_x(_cam),
        y: camera_get_view_y(_cam),
        w: camera_get_view_width(_cam),
        h: camera_get_view_height(_cam)
    };

    var _v = global.lt_view;
    var _s_light = global.lt_w / _v.w;        // light buffer px per world px
    var _s_full = global.lt_full_w / _v.w;    // window px per world px

    var _prev_filter = gpu_get_texfilter();
    gpu_set_texfilter(true);

    shader_reset();
    matrix_set(matrix_world, matrix_build_identity());
    gpu_set_blendmode(bm_normal);

    light_pass_emissive(_s_light);
    light_pass_lights(_s_light);
    light_pass_bloom();
    light_pass_composite();

    // Put the result over the scene. World space, so the camera applies.
    matrix_set(matrix_world, matrix_build_identity());
    gpu_set_blendmode(bm_normal);
    draw_surface_ext(global.lt_final, _v.x, _v.y, _v.w / global.lt_full_w, _v.h / global.lt_full_h, 0, c_white, 1);

    gpu_set_texfilter(_prev_filter);
    matrix_set(matrix_world, matrix_build_identity());
}

// Ambient occlusion mask: walls grey, floor white, then blurred. Open floor stays 1,
// floor next to a wall drops toward 1 - strength. Multiplying the floor by it darkens it.
function light_pass_ao(_s) {
    var _g = round(255 * (1 - LIGHT_AO_STRENGTH));
    var _c = make_colour_rgb(_g, _g, _g);
    var _px = max(0.5, LIGHT_AO_RADIUS * _s / 4);   // 4 taps out = the full radius

    surface_set_target(global.lt_wall);
    draw_clear(c_white);
    matrix_set(matrix_world, light_matrix(_s));
    gpu_set_blendmode(bm_normal);
    var _walls = light_wall_list();
    for (var i = 0; i < array_length(_walls); i++) {
        var _r = light_wall_rect(_walls[i]);
        draw_rectangle_colour(_r.x1, _r.y1, _r.x2, _r.y2, _c, _c, _c, _c, false);
    }
    matrix_set(matrix_world, matrix_build_identity());
    surface_reset_target();

    // Horizontal blur into the temp buffer (the shadow pass uses it later, after this)
    surface_set_target(global.lt_occ_tmp);
    draw_clear(c_black);
    shader_set(shd_lt_blur);
    shader_set_uniform_f(global.lt_u.blur_dir, _px / global.lt_w, 0);
    draw_surface_ext(global.lt_wall, 0, 0, 1, 1, 0, c_white, 1);
    shader_reset();
    surface_reset_target();

    // Vertical blur into the AO map
    surface_set_target(global.lt_ao);
    draw_clear(c_white);
    shader_set(shd_lt_blur);
    shader_set_uniform_f(global.lt_u.blur_dir, 0, _px / global.lt_h);
    draw_surface_ext(global.lt_occ_tmp, 0, 0, 1, 1, 0, c_white, 1);
    shader_reset();
    surface_reset_target();
}

// Draws the AO overlay on the floor. Runs from obj_ao_overlay, at a depth between
// the floor (100) and the walls and entities (10 and below), so they are not darkened.
function light_draw_ao() {
    if (!global.light_active) exit;
    if (!variable_global_exists("lt_ready") || !global.lt_ready) exit;
    light_surfaces_ensure();

    var _cam = view_camera[0];
    global.lt_view = {
        x: camera_get_view_x(_cam),
        y: camera_get_view_y(_cam),
        w: camera_get_view_width(_cam),
        h: camera_get_view_height(_cam)
    };
    var _v = global.lt_view;
    light_pass_ao(global.lt_w / _v.w);

    var _prev_filter = gpu_get_texfilter();
    gpu_set_texfilter(true);
    matrix_set(matrix_world, matrix_build_identity());
    gpu_set_blendmode_ext(bm_dest_color, bm_zero);   // multiply: result = overlay x what is below
    draw_surface_ext(global.lt_ao, _v.x, _v.y, _v.w / global.lt_w, _v.h / global.lt_h, 0, c_white, 1);
    gpu_set_blendmode(bm_normal);
    gpu_set_texfilter(_prev_filter);
}

// Pass 2: glows that are not shadowed. Burning enemies and gas particles.
function light_pass_emissive(_s) {
    surface_set_target(global.lt_emit);
    draw_clear(c_black);
    matrix_set(matrix_world, light_matrix(_s));
    gpu_set_blendmode(bm_add);

    shader_set(shd_lt_falloff);

    var _glows = global.light_glow;
    for (var i = 0; i < array_length(_glows); i++) {
        var _g = _glows[i];
        light_bind(_g, 0);
        light_draw_quad(_g.x, _g.y, _g.radius);
    }

    light_draw_gas_glows();

    shader_reset();
    gpu_set_blendmode(bm_normal);
    matrix_set(matrix_world, matrix_build_identity());
    surface_reset_target();
}

// One glow per gas particle. Fluorescent gas glows in its own colour. Ignited gas
// glows orange and bigger. The glow fades out with the gas.
function light_draw_gas_glows() {
    if (!variable_global_exists("spray_gas")) return;

    var _v = global.lt_view;
    var _m = LIGHT_GLOW_MAX_RADIUS;
    var _gas = global.spray_gas;
    var _tmp = global.lt_tmp;

    for (var i = 0; i < array_length(_gas); i++) {
        var _p = _gas[i];
        var _prof = _p.profile;
        if (!_prof.glow_on) continue;

        if (_p.x < _v.x - _m || _p.x > _v.x + _v.w + _m) continue;
        if (_p.y < _v.y - _m || _p.y > _v.y + _v.h + _m) continue;

        // Same fade as spray_draw(), so the glow goes out with the cloud
        var _fade_start = 1 - SPRAY_GAS_FADE;
        var _prog = clamp(_p.age / max(1, _p.life), 0, 1);
        var _fade = (_prog <= _fade_start) ? 1 : 1 - (_prog - _fade_start) / SPRAY_GAS_FADE;

        var _half = spray_gas_half(_p);
        var _cr;
        var _cg;
        var _cb;
        var _k;

        if (_prof.lit) {
            // Ignited: bigger, in the cloud's own colour
            _tmp.radius = min(_m, _half * LIGHT_LIT_GLOW_MULT + 12);
            _cr = color_get_red(_prof.color) / 255;
            _cg = color_get_green(_prof.color) / 255;
            _cb = color_get_blue(_prof.color) / 255;
            _k = LIGHT_LIT_GLOW_STR;
        } else {
            // Fluorescent: the cloud's own colour
            _tmp.radius = min(_m, _half * 1.2 + 6);
            _cr = color_get_red(_prof.color) / 255;
            _cg = color_get_green(_prof.color) / 255;
            _cb = color_get_blue(_prof.color) / 255;
            _k = LIGHT_GLOW_STR;
        }

        _tmp.x = _p.x;
        _tmp.y = _p.y;
        _tmp.soft = max(1, _tmp.radius * 0.5);
        _tmp.r = _cr * _k * _fade;
        _tmp.g = _cg * _k * _fade;
        _tmp.b = _cb * _k * _fade;
        _tmp.dir = 0;
        _tmp.fov = 360;
        _tmp.shadow = false;

        light_bind(_tmp, 0);
        light_draw_quad(_tmp.x, _tmp.y, _tmp.radius);
    }
}

// Pass 3: shadowed lights. Each one gets its own occlusion map first.
function light_pass_lights(_s) {
    var _list = global.light_list;
    var _shadowed = 0;
    var _amb = round(LIGHT_AMBIENT * 255);

    surface_set_target(global.lt_light);
    draw_clear(make_color_rgb(_amb, _amb, _amb));
    gpu_set_blendmode(bm_add);

    for (var i = 0; i < array_length(_list); i++) {
        var _l = _list[i];
        if (!light_visible(_l)) continue;

        if (_l.shadow) {
            // Past the cap, skip the light. Drawing it unshadowed would show through walls.
            if (_shadowed >= LIGHT_MAX_SHADOWED) continue;
            _shadowed++;

            light_pass_occlusion(_l, _s);

            //surface_set_target(global.lt_light);
            gpu_set_blendmode(bm_add);
        }

        matrix_set(matrix_world, light_matrix(_s));
        shader_set(shd_lt_falloff);
        light_bind(_l, _l.shadow ? 1 : 0);
        light_draw_quad(_l.x, _l.y, _l.radius);
        shader_reset();
    }

    gpu_set_blendmode(bm_normal);
    matrix_set(matrix_world, matrix_build_identity());
    surface_reset_target();
}

// Occlusion map for one light: white where it can see, black in the shadows.
function light_pass_occlusion(_l, _s) {
    surface_set_target(global.lt_occ);
    draw_clear(make_colour_rgb(255, 0, 0));   // red 1 = lit, green 0 = no distance yet
    matrix_set(matrix_world, light_matrix(_s));
    gpu_set_blendmode(bm_normal);

    shader_set(shd_lt_occ);
    shader_set_uniform_f(global.lt_u.occ_lpos, _l.x, _l.y);
    shader_set_uniform_f(global.lt_u.occ_reach, LIGHT_SHADOW_REACH);
    light_submit(global.lt_vb_occ);
    shader_reset();

    // Walls are never shadowed: they go over the shadows as lit, so the shadow sits below them
    light_submit(global.lt_vb_fill);

    surface_reset_target();
}

// Pass 4: bloom. Bright parts of the lit image, blurred in two rounds.
function light_pass_bloom() {
    var _u = global.lt_u;

    surface_set_target(global.lt_bloom_a);
    draw_clear(c_black);
    matrix_set(matrix_world, matrix_build_identity());
    gpu_set_blendmode(bm_normal);

    shader_set(shd_lt_bright);
    shader_set_uniform_f(_u.br_threshold, LIGHT_BLOOM_THRESHOLD);
    texture_set_stage(_u.br_light, surface_get_texture(global.lt_light));
    texture_set_stage(_u.br_emit, surface_get_texture(global.lt_emit));
    draw_surface_ext(application_surface, 0, 0, global.lt_bw / global.lt_full_w, global.lt_bh / global.lt_full_h, 0, c_white, 1);
    shader_reset();
    surface_reset_target();

    light_blur(global.lt_bloom_a, global.lt_bloom_b, 1, false);
    light_blur(global.lt_bloom_b, global.lt_bloom_a, 1, true);
    light_blur(global.lt_bloom_a, global.lt_bloom_b, 2, false);
    light_blur(global.lt_bloom_b, global.lt_bloom_a, 2, true);
}

// One separable blur pass. _step is the tap spacing in buffer pixels.
function light_blur(_src, _dst, _step, _vertical) {
    surface_set_target(_dst);
    draw_clear(c_black);
    matrix_set(matrix_world, matrix_build_identity());
    gpu_set_blendmode(bm_normal);

    shader_set(shd_lt_blur);
    shader_set_uniform_f(global.lt_u.blur_dir,
        _vertical ? 0 : _step / global.lt_bw,
        _vertical ? _step / global.lt_bh : 0);
    draw_surface_ext(_src, 0, 0, 1, 1, 0, c_white, 1);
    shader_reset();

    surface_reset_target();
}

// Pass 5: composite. scene * light + emissive + bloom.
function light_pass_composite() {
    var _u = global.lt_u;

    surface_set_target(global.lt_final);
    draw_clear(c_black);
    matrix_set(matrix_world, matrix_build_identity());
    gpu_set_blendmode(bm_normal);

    shader_set(shd_lt_composite);
    texture_set_stage(_u.cp_light, surface_get_texture(global.lt_light));
    texture_set_stage(_u.cp_emit, surface_get_texture(global.lt_emit));
    texture_set_stage(_u.cp_bloom, surface_get_texture(global.lt_bloom_a));

    shader_set_uniform_f(_u.cp_bloom_str, LIGHT_BLOOM_STRENGTH);
	shader_set_uniform_f(_u.cp_light_max, LIGHT_MAX_BRIGHTNESS);

    draw_surface_ext(application_surface, 0, 0, 1, 1, 0, c_white, 1);
    shader_reset();

    surface_reset_target();
}
