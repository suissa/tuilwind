# Actor component adapters

Source `actors.sh` after `actor.sh`. The adapters store state in the existing Actor record store; they do not start a second event loop or create background processes. The application remains responsible for scheduling ticks and rendering in its existing event loop.

## Implemented adapters

- **Tabs:** `tuish_tabs_init ID comma-separated-ids`, `tuish_tabs_select ID INDEX`, `tuish_tabs_move ID [-1|1]`. Selection indices are zero-based and wrap on movement.
- **Paginator:** `tuish_paginator_init ID TOTAL_ITEMS ITEMS_PER_PAGE`, `tuish_paginator_jump ID PAGE`, `tuish_paginator_move ID [-1|1]`, `tuish_paginator_resize ID ITEMS_PER_PAGE`. Page indices are zero-based; invalid indices are rejected and movement clamps at the ends.
- **Confirmation:** `tuish_confirm_init ID TITLE MESSAGE`, `tuish_confirm_resolve ID [confirmed|cancelled]`. A dialog resolves exactly once.
- **KeyMap:** `tuish_keymap_bind ID KEY ACTION`, `tuish_keymap_match ID KEY`. Bindings are exact-match and duplicate keys are rejected. The resolved action is returned in `TUISH_KEYMAP_ACTION`.
- **Help:** `tuish_help_from_keymap HELP_ID KEYMAP_ID`, `tuish_help_toggle ID`, `tuish_help_render ID`. Help derives from the active keymap.
- **Spinner:** `tuish_spinner_start ID`, `tuish_spinner_stop ID`, `tuish_spinner_tick ID`. The host owns tick cadence; the adapter cycles through a fixed four-frame sequence.
- **Cursor:** `tuish_cursor_focus ID [0|1]`, `tuish_cursor_move ID POSITION`, `tuish_cursor_tick ID`. The cursor is hidden when unfocused.
- **Timer:** `tuish_timer_start ID MONOTONIC_NOW_MS DURATION_MS`, `tuish_timer_pause ID`, `tuish_timer_resume ID`, `tuish_timer_tick ID ELAPSED_MS`, `tuish_timer_reset ID`. The host supplies monotonic elapsed time; no wall-clock source or timer process is started.

All mutators validate their inputs and return non-zero for invalid transitions. Lifecycle and terminal restoration remain owned by the Actor runtime and TUI host.