#!/bin/sh

# SPDX-License-Identifier: ISC
set -uf
TESTS_DIR="$(cd "$(dirname "$0")/.." && pwd)"
. "$TESTS_DIR/lib/test_framework.sh"
. "$TESTS_DIR/../src/actor.sh"

_actor_test_callback () { ACTOR_CALLBACK="$1:$2"; }
printf 'Unit tests: Actor runtime and component behaviors\n'

for kind in progress slide-motion table tree split-view text-input text-area viewport spinner tabs mouse-adapter fullscreen command-launcher list help keymap cursor confirm-dialog file-picker timer paginator markdown code-editor bics-plugin bics-plugin-cli
do
	id="actor_$kind"
	tuish_actor_create "$id" "$kind" || { assert_eq failed created "$kind registers"; continue; }
	tuish_actor_get "$id" kind
	assert_eq "$TUISH_ACTOR_VALUE" "$kind" "$kind registered with its own type"
	tuish_actor_on "$id" message _actor_test_callback
	tuish_actor_start "$id"
	tuish_actor_get "$id" lifecycle
	assert_eq "$TUISH_ACTOR_VALUE" running "$kind starts"
	tuish_actor_send "$id" ping
	assert_eq "$ACTOR_CALLBACK" "$id:ping" "$kind receives messages"
	tuish_actor_set "$id" item_count 3
	tuish_actor_step "$id" next
	tuish_actor_get "$id" selected_index
	assert_eq "$TUISH_ACTOR_VALUE" 1 "$kind next selection"
	case "$kind" in
		progress) tuish_actor_action "$id" set 42; tuish_actor_get "$id" percent; assert_eq "$TUISH_ACTOR_VALUE" 42 "progress updates percentage";;
		slide-motion) tuish_actor_action "$id" seek 12; tuish_actor_get "$id" current_frame; assert_eq "$TUISH_ACTOR_VALUE" 12 "slide motion seeks frame";;
		table|list|tabs|command-launcher) tuish_actor_action "$id" filter active; tuish_actor_get "$id" filter; assert_eq "$TUISH_ACTOR_VALUE" active "$kind filters";;
		tree|help) tuish_actor_action "$id" toggle; tuish_actor_get "$id" expanded; assert_eq "$TUISH_ACTOR_VALUE" 1 "$kind toggles state";;
		split-view) tuish_actor_action "$id" ratio 60; tuish_actor_get "$id" split_ratio; assert_eq "$TUISH_ACTOR_VALUE" 60 "split view ratio";;
		text-input|text-area|code-editor) tuish_actor_action "$id" input hello; tuish_actor_get "$id" value; assert_eq "$TUISH_ACTOR_VALUE" hello "$kind accepts text";;
		viewport) tuish_actor_action "$id" scroll 3; tuish_actor_get "$id" offset; assert_eq "$TUISH_ACTOR_VALUE" 3 "viewport scrolls";;
		spinner) tuish_actor_action "$id" tick; tuish_actor_get "$id" frame_index; assert_eq "$TUISH_ACTOR_VALUE" 1 "spinner advances";;
		mouse-adapter) tuish_actor_action "$id" position 4,8; tuish_actor_get "$id" pointer; assert_eq "$TUISH_ACTOR_VALUE" 4,8 "mouse stores pointer";;
		fullscreen) tuish_actor_action "$id" enter; tuish_actor_get "$id" active; assert_eq "$TUISH_ACTOR_VALUE" 1 "fullscreen enters";;
		keymap) tuish_actor_action "$id" bind ctrl-x; tuish_actor_get "$id" binding; assert_eq "$TUISH_ACTOR_VALUE" ctrl-x "keymap binds";;
		cursor) tuish_actor_action "$id" move 3,2; tuish_actor_get "$id" position; assert_eq "$TUISH_ACTOR_VALUE" 3,2 "cursor moves";;
		confirm-dialog) tuish_actor_action "$id" confirm; tuish_actor_get "$id" result; assert_eq "$TUISH_ACTOR_VALUE" confirmed "confirm dialog resolves";;
		file-picker) tuish_actor_action "$id" navigate /tmp; tuish_actor_get "$id" path; assert_eq "$TUISH_ACTOR_VALUE" /tmp "file picker navigates";;
		timer) tuish_actor_set "$id" remaining_ms 500; tuish_actor_action "$id" tick 100; tuish_actor_get "$id" remaining_ms; assert_eq "$TUISH_ACTOR_VALUE" 400 "timer ticks";;
		paginator) tuish_actor_action "$id" next; tuish_actor_get "$id" page; assert_eq "$TUISH_ACTOR_VALUE" 1 "paginator advances";;
		markdown) tuish_actor_action "$id" source '# title'; tuish_actor_get "$id" source; assert_eq "$TUISH_ACTOR_VALUE" '# title' "markdown source updates";;
		bics-plugin) tuish_actor_action "$id" register; tuish_actor_get "$id" plugin_state; assert_eq "$TUISH_ACTOR_VALUE" registered "BICS plugin registers";;
		bics-plugin-cli) tuish_actor_action "$id" validate; tuish_actor_get "$id" cli_action; assert_eq "$TUISH_ACTOR_VALUE" validate "BICS plugin CLI action";;
	esac
	tuish_actor_destroy "$id"
	case " $TUISH_ACTORS " in *" $id "*) assert_eq present absent "$kind destroyed";; *) assert_eq absent absent "$kind destroyed";; esac
done

# Invalid parent references and unsafe values must not corrupt the registry.
_actor_status=0
tuish_actor_create orphan list missing_parent || _actor_status=$?
assert_eq "$_actor_status" 4 "unknown parent is rejected"
tuish_actor_create parent list
_actor_status=0
tuish_actor_create parent list || _actor_status=$?
assert_eq "$_actor_status" 3 "duplicate actor IDs are rejected"
tuish_actor_create child list parent
_actor_status=0
tuish_actor_set child unsafe "bad|record" || _actor_status=$?
assert_eq "$_actor_status" 2 "record separators are rejected"
_actor_status=0
tuish_actor_action child seek "1; touch /tmp/pwned" || _actor_status=$?

assert_eq "$_actor_status" 2 "non-numeric action values are rejected"
tuish_actor_destroy child
tuish_actor_destroy parent

tuish_actor_create demo list
tuish_actor_set demo item_count 2
tuish_actor_step demo select 1
tuish_actor_get demo selected_index
assert_eq "$TUISH_ACTOR_VALUE" 1 "explicit selection updates index"
tuish_actor_step demo progress 50
_tuish_step_status=0
tuish_actor_step demo progress 150 || _tuish_step_status=$?
assert_eq "$_tuish_step_status" 2 "invalid progress is rejected"
tuish_actor_count
assert_eq "$TUISH_ACTOR_COUNT" 1 "actor registry count"
tuish_actor_destroy demo
test_summary


# Additional state-transition adapter coverage
. "$TESTS_DIR/../src/actors.sh"
printf 'Unit tests: additional Actor component adapters\\n'
tuish_actor_create tabs_extra tabs
tuish_tabs_init tabs_extra 'home,search,settings'
tuish_tabs_move tabs_extra 1
tuish_actor_get tabs_extra active_index
assert_eq "$TUISH_ACTOR_VALUE" 1 'tabs advance'
tuish_tabs_move tabs_extra -1
tuish_actor_get tabs_extra active_index
assert_eq "$TUISH_ACTOR_VALUE" 0 'tabs wrap backwards'
_status=0
tuish_tabs_select tabs_extra 3 || _status=$?
assert_eq "$_status" 2 'tabs reject out-of-range selection'

tuish_actor_create pages_extra paginator
tuish_paginator_init pages_extra 23 10
tuish_paginator_move pages_extra 1
tuish_actor_get pages_extra page_index
assert_eq "$TUISH_ACTOR_VALUE" 1 'paginator advances'
tuish_paginator_jump pages_extra 2
tuish_actor_get pages_extra page_index
assert_eq "$TUISH_ACTOR_VALUE" 2 'paginator jumps'
_status=0
tuish_paginator_jump pages_extra 3 || _status=$?
assert_eq "$_status" 2 'paginator rejects invalid page'

tuish_actor_create dialog_extra confirm-dialog
tuish_confirm_init dialog_extra 'Delete?' 'Confirm deletion'
tuish_confirm_resolve dialog_extra cancelled
tuish_actor_get dialog_extra result
assert_eq "$TUISH_ACTOR_VALUE" cancelled 'confirmation records cancellation'
_status=0
tuish_confirm_resolve dialog_extra confirmed || _status=$?
assert_eq "$_status" 1 'confirmation resolves only once'

tuish_actor_create keys_extra keymap
tuish_keymap_bind keys_extra ctrl-q quit
tuish_keymap_match keys_extra ctrl-q
assert_eq "$TUISH_KEYMAP_ACTION" quit 'keymap resolves exact key'
_status=0
tuish_keymap_bind keys_extra ctrl-q other || _status=$?
assert_eq "$_status" 3 'keymap rejects duplicate keys'

tuish_actor_create timer_extra timer
tuish_timer_start timer_extra 1000 250
tuish_timer_tick timer_extra 100
tuish_actor_get timer_extra remaining_ms
assert_eq "$TUISH_ACTOR_VALUE" 150 'timer decrements from monotonic delta'
tuish_timer_pause timer_extra
_status=0
tuish_timer_tick timer_extra 50 || _status=$?
assert_eq "$_status" 1 'paused timer ignores ticks'
tuish_timer_resume timer_extra
tuish_timer_tick timer_extra 200
tuish_actor_get timer_extra remaining_ms
assert_eq "$TUISH_ACTOR_VALUE" 0 'timer clamps at zero'
tuish_actor_get timer_extra running
assert_eq "$TUISH_ACTOR_VALUE" 0 'timer stops at completion'
tuish_actor_destroy tabs_extra
tuish_actor_destroy pages_extra
tuish_actor_destroy dialog_extra
tuish_actor_destroy keys_extra
tuish_actor_destroy timer_extra
test_summary
