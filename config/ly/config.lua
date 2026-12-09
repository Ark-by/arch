-- Конфиг ly (Arch: /etc/ly/config.lua).
-- Переопределяем только то, что нужно: остальное берётся из дефолтов бинаря.
-- Проверка: ly --validate-config /etc/ly/config.lua

ly = {
    -- ── Оформление (палитра ark / tokyonight) ────────────────────────────
    bg        = 0x001a1b26,
    fg        = 0x00c0caf5,
    border_fg = 0x007aa2f7,
    error_fg  = 0x01f7768e,

    blank_box    = true,
    hide_borders = false,
    box_title    = "ark",
    input_len    = 24,
    text_in_center = false,

    -- ── Поведение ────────────────────────────────────────────────────────
    animation             = "matrix",
    cmatrix_fg            = 0x003d59a0,
    animation_frame_delay = 5,
    animation_timeout_sec = 0,

    clock          = "%H:%M",
    lang           = "ru",
    numlock        = true,
    clear_password = true,
    auth_fails     = 3,
    default_input  = "login",
    shell          = true,

    -- ── Углы экрана ──────────────────────────────────────────────────────
    corner_top_left     = "shutdown,restart,britup,britdown,password battery",
    corner_top_right    = "clock numlock,capslock",
    corner_bottom_left  = "version",
    corner_bottom_right = "labels",

    -- ── Логи ─────────────────────────────────────────────────────────────
    ly_log      = "/var/log/ly.log",
    session_log = ".local/state/ly-session.log",
}
