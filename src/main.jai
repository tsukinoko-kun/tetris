BOARD_WIDTH  :: 10;
BOARD_HEIGHT :: 20;
MARGIN_CELLS  :: 1;
SIDEBAR_CELLS :: 6;
LAYOUT_WIDTH_CELLS  :: MARGIN_CELLS + BOARD_WIDTH + MARGIN_CELLS + SIDEBAR_CELLS;
LAYOUT_HEIGHT_CELLS :: MARGIN_CELLS + BOARD_HEIGHT + MARGIN_CELLS;
INITIAL_CELL_SIZE   :: 30;
FALL_SECONDS :: 0.5;

FONT_DATA :: #run read_entire_file(tprint("%../data/OpenSans-BoldItalic.ttf", #filepath));

Piece_Kind :: enum u8 { I; O; T; S; Z; J; L; }

Cell :: struct { x, y: int; }

Shape :: struct {
    box_size: int;
    cells: [4] Cell;
}

SHAPES :: Shape.[
    .{4, .[.{0,1}, .{1,1}, .{2,1}, .{3,1}]},
    .{2, .[.{0,0}, .{1,0}, .{0,1}, .{1,1}]},
    .{3, .[.{1,0}, .{0,1}, .{1,1}, .{2,1}]},
    .{3, .[.{1,0}, .{2,0}, .{0,1}, .{1,1}]},
    .{3, .[.{0,0}, .{1,0}, .{1,1}, .{2,1}]},
    .{3, .[.{0,0}, .{0,1}, .{1,1}, .{2,1}]},
    .{3, .[.{2,0}, .{0,1}, .{1,1}, .{2,1}]},
];

COLORS :: Vector4.[
    .{0.3, 0.9, 0.9, 1},
    .{0.9, 0.9, 0.3, 1},
    .{0.7, 0.3, 0.9, 1},
    .{0.3, 0.9, 0.3, 1},
    .{0.9, 0.3, 0.3, 1},
    .{0.3, 0.4, 0.9, 1},
    .{0.9, 0.6, 0.2, 1},
];

LINE_SCORES :: int.[0, 100, 300, 500, 800];

Board_Cell :: enum u8 { EMPTY; I; O; T; S; Z; J; L; }

Falling_Piece :: struct {
    kind: Piece_Kind;
    x, y: int;
    rotation: int;
}

Game :: struct {
    board: [BOARD_HEIGHT][BOARD_WIDTH] Board_Cell;
    current: Falling_Piece;
    next: Piece_Kind;
    score: int;
    fall_timer: float64;
}

piece_cells :: (piece: Falling_Piece) -> [4] Cell {
    shape := SHAPES[piece.kind];
    result: [4] Cell;
    for shape.cells {
        c := it;
        for 1..piece.rotation  c = .{shape.box_size - 1 - c.y, c.x};
        result[it_index] = .{piece.x + c.x, piece.y + c.y};
    }
    return result;
}

fits :: (game: *Game, piece: Falling_Piece) -> bool {
    for piece_cells(piece) {
        if it.x < 0 || it.x >= BOARD_WIDTH || it.y < 0 || it.y >= BOARD_HEIGHT return false;
        if game.board[it.y][it.x] != .EMPTY return false;
    }
    return true;
}

random_kind :: () -> Piece_Kind {
    return cast(Piece_Kind) (random_get() % SHAPES.count);
}

spawn :: (game: *Game) {
    game.current = .{kind = game.next, x = BOARD_WIDTH / 2 - 2, y = 0};
    game.next = random_kind();
    if !fits(game, game.current)  reset(game);
}

reset :: (game: *Game) {
    game.* = .{};
    game.next = random_kind();
    spawn(game);
}

try_move :: (game: *Game, dx: int, dy: int, rotate: int) -> bool {
    moved := game.current;
    moved.x += dx;
    moved.y += dy;
    moved.rotation = (moved.rotation + rotate) % 4;
    if !fits(game, moved) return false;
    game.current = moved;
    return true;
}

lock_piece :: (game: *Game) {
    for piece_cells(game.current)  game.board[it.y][it.x] = cast(Board_Cell) (game.current.kind + 1);

    cleared := 0;
    y := BOARD_HEIGHT - 1;
    while y >= 0 {
        full := true;
        for game.board[y]  if it == .EMPTY  full = false;
        if full {
            for < row: 1..y  game.board[row] = game.board[row - 1];
            for * game.board[0]  it.* = .EMPTY;
            cleared += 1;
        } else {
            y -= 1;
        }
    }
    game.score += LINE_SCORES[cleared];
    spawn(game);
}

step_down :: (game: *Game) {
    if !try_move(game, 0, 1, 0)  lock_piece(game);
    game.fall_timer = 0;
}

handle_key :: (game: *Game, key: Input.Key_Code) {
    if key == {
        case .ARROW_LEFT;  try_move(game, -1, 0, 0);
        case .ARROW_RIGHT; try_move(game,  1, 0, 0);
        case .ARROW_UP;    try_move(game,  0, 0, 1);
        case .ARROW_DOWN;  step_down(game);
        case .SPACEBAR;
            while try_move(game, 0, 1, 0) {}
            lock_piece(game);
            game.fall_timer = 0;
    }
}

Layout :: struct {
    cell_size: int;
    board_x, board_y: int;
    sidebar_x: int;
}

layout_for_window :: (width: s32, height: s32) -> Layout {
    cell_size := max(1, min(width / LAYOUT_WIDTH_CELLS, height / LAYOUT_HEIGHT_CELLS));
    origin_x := (width  - cell_size * LAYOUT_WIDTH_CELLS)  / 2;
    origin_y := (height - cell_size * LAYOUT_HEIGHT_CELLS) / 2;
    board_x := origin_x + MARGIN_CELLS * cell_size;
    return .{
        cell_size = cell_size,
        board_x   = board_x,
        board_y   = origin_y + MARGIN_CELLS * cell_size,
        sidebar_x = board_x + (BOARD_WIDTH + MARGIN_CELLS) * cell_size,
    };
}

draw_cell :: (layout: Layout, x: int, y: int, color: Vector4) {
    x0 := cast(float) x + 1;
    y0 := cast(float) y + 1;
    Simp.immediate_quad(x0, y0, x0 + layout.cell_size - 2, y0 + layout.cell_size - 2, color);
}

draw :: (game: *Game, layout: Layout, font: *Simp.Dynamic_Font) {
    Simp.clear_render_target(0.1, 0.1, 0.15, 1);
    Simp.set_shader_for_color();

    cs := layout.cell_size;
    bx := layout.board_x;
    by := layout.board_y;

    Simp.immediate_quad(cast(float) bx, cast(float) by, cast(float) (bx + BOARD_WIDTH * cs), cast(float) (by + BOARD_HEIGHT * cs), .{0.05, 0.05, 0.08, 1});

    for row, y: game.board {
        for cell, x: row {
            if cell == .EMPTY continue;
            draw_cell(layout, bx + x * cs, by + y * cs, COLORS[cell - 1]);
        }
    }

    for piece_cells(game.current)  draw_cell(layout, bx + it.x * cs, by + it.y * cs, COLORS[game.current.kind]);

    Simp.draw_text(font, layout.sidebar_x, by + font.character_height, tprint("Score: %", game.score));

    preview_y := by + font.character_height * 2;
    for SHAPES[game.next].cells  draw_cell(layout, layout.sidebar_x + it.x * cs, preview_y + it.y * cs, COLORS[game.next]);

    Simp.immediate_flush();
}

main :: () {
    window_width  : s32 = LAYOUT_WIDTH_CELLS  * INITIAL_CELL_SIZE;
    window_height : s32 = LAYOUT_HEIGHT_CELLS * INITIAL_CELL_SIZE;
    window := create_window(window_width, window_height, "Tetris");
    Simp.prepare_window(window, wanted_msaa = 1);
    Simp.set_render_target(window, .LEFT_HANDED);

    random_seed(cast(u64) current_time_monotonic().low);

    font: *Simp.Dynamic_Font;

    game: Game;
    reset(*game);
    last_time := seconds_since_init();

    while true {
        Input.update_window_events();

        for Input.get_window_resizes() {
            Simp.update_window(it.window);
            if it.window == window {
                window_width  = it.width;
                window_height = it.height;
            }
        }

        for Input.events_this_frame {
            if it.type == .QUIT return;
            if it.type != .KEYBOARD || !it.key_pressed continue;
            if it.key_code == .ESCAPE return;
            handle_key(*game, it.key_code);
        }

        now := seconds_since_init();
        game.fall_timer += now - last_time;
        last_time = now;
        if game.fall_timer >= FALL_SECONDS  step_down(*game);

        layout := layout_for_window(window_width, window_height);
        if !font || font.character_height != layout.cell_size {
            font = Simp.get_font_at_size(cast([] u8) FONT_DATA, layout.cell_size);
            assert(font != null, "Failed to load embedded font at size %", layout.cell_size);
        }
        draw(*game, layout, font);
        Simp.swap_buffers(window);

        reset_temporary_storage();
    }
}

#import "Basic";
#import "File";
#import "Math";
#import "Random";
#import "Window_Creation";
Simp  :: #import "Simp";
Input :: #import "Input";
