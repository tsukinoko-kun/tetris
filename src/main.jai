main :: () {
    window := create_window(800, 600, "Tetris");
    Simp.prepare_window(window, wanted_msaa = 1);
    Simp.set_render_target(window);

    while true {
        Input.update_window_events();

        for Input.get_window_resizes() Simp.update_window(it.window);

        for Input.events_this_frame {
            if it.type == .QUIT return;
            if it.type == .KEYBOARD && it.key_pressed && it.key_code == .ESCAPE return;
        }

        width, height := Simp.get_render_dimensions(window);
        Simp.clear_render_target(0.1, 0.1, 0.15, 1);
        Simp.set_shader_for_color();
        size := 100.0;
        Simp.immediate_quad((width - size) / 2, (height - size) / 2, (width + size) / 2, (height + size) / 2, .{0.9, 0.3, 0.3, 1});
        Simp.immediate_flush();
        Simp.swap_buffers(window);

        reset_temporary_storage();
    }
}

#import "Basic";
#import "Window_Creation";
Simp  :: #import "Simp";
Input :: #import "Input";
