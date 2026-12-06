#!/bin/sh
# SPDX-License-Identifier: ISC
# src/actors.sh - deterministic component adapters for the Actor runtime.
# Source after actor.sh. State is kept in Actor properties; no subprocesses.

if test -n "${_tuish_actors_loaded:-}"; then return 0; fi
_tuish_actors_loaded=1

_tuish_component_uint () { case "${1-}" in ''|*[!0-9]*) return 1;; esac; }
_tuish_component_actor () {
  command -v tuish_actor_exists >/dev/null 2>&1 && tuish_actor_exists "$1"
}
_tuish_component_get_uint () {
  tuish_actor_get "$1" "$2" || return 1
  _tuish_component_uint "$TUISH_ACTOR_VALUE" || return 2
  TUISH_COMPONENT_VALUE=$TUISH_ACTOR_VALUE
}

# Tabs: stable IDs are stored separately from the selected numeric index.
tuish_tabs_init () {
  local _id=$1 _ids=${2-} _count=0 _item
  test -n "$_ids" || return 2
  case "$_ids" in *'|'*|*'
'*) return 2;; esac
  _old_ifs=$IFS; IFS=,
  for _item in $_ids; do
    test -n "$_item" || { IFS=$_old_ifs; return 2; }
    _count=$((_count + 1))
  done
  IFS=$_old_ifs
  tuish_actor_set "$_id" tab_ids "$_ids" &&
  tuish_actor_set "$_id" tab_count "$_count" &&
  tuish_actor_set "$_id" active_index 0
}
tuish_tabs_select () {
  local _id=$1 _index=$2 _count
  _tuish_component_uint "$_index" || return 2
  _tuish_component_get_uint "$_id" tab_count || return
  _count=$TUISH_COMPONENT_VALUE
  test "$_count" -gt 0 && test "$_index" -lt "$_count" || return 2
  tuish_actor_set "$_id" active_index "$_index" &&
    tuish_actor_emit "$_id" select "$_index"
}
tuish_tabs_move () {
  local _id=$1 _delta=${2:-1} _index _count
  case "$_delta" in -1|1) ;; *) return 2;; esac
  _tuish_component_get_uint "$_id" active_index || return
  _index=$TUISH_COMPONENT_VALUE
  _tuish_component_get_uint "$_id" tab_count || return
  _count=$TUISH_COMPONENT_VALUE
  test "$_count" -gt 0 || return 1
  _index=$(( (_index + _delta + _count) % _count ))
  tuish_tabs_select "$_id" "$_index"
}

# Paginator uses zero-based page indices and clamps every transition.
tuish_paginator_init () {
  local _id=$1 _items=$2 _per_page=$3 _pages
  _tuish_component_uint "$_items" && _tuish_component_uint "$_per_page" || return 2
  test "$_per_page" -gt 0 || return 2
  _pages=$(( (_items + _per_page - 1) / _per_page ))
  tuish_actor_set "$_id" total_items "$_items" &&
  tuish_actor_set "$_id" items_per_page "$_per_page" &&
  tuish_actor_set "$_id" page_count "$_pages" &&
  tuish_actor_set "$_id" page_index 0
}
tuish_paginator_jump () {
  local _id=$1 _page=$2 _pages
  _tuish_component_uint "$_page" || return 2
  _tuish_component_get_uint "$_id" page_count || return
  _pages=$TUISH_COMPONENT_VALUE
  if test "$_pages" -eq 0; then test "$_page" -eq 0 || return 2
  else test "$_page" -lt "$_pages" || return 2
  fi
  tuish_actor_set "$_id" page_index "$_page" &&
    tuish_actor_emit "$_id" page "$_page"
}
tuish_paginator_move () {
  local _id=$1 _delta=${2:-1} _page _pages
  case "$_delta" in -1|1) ;; *) return 2;; esac
  _tuish_component_get_uint "$_id" page_index || return
  _page=$TUISH_COMPONENT_VALUE
  _tuish_component_get_uint "$_id" page_count || return
  _pages=$TUISH_COMPONENT_VALUE
  test "$_pages" -gt 0 || return 1
  _page=$((_page + _delta))
  test "$_page" -ge 0 || _page=0
  test "$_page" -lt "$_pages" || _page=$((_pages - 1))
  tuish_paginator_jump "$_id" "$_page"
}
tuish_paginator_resize () {
  local _id=$1 _per_page=$2 _items
  _tuish_component_uint "$_per_page" && test "$_per_page" -gt 0 || return 2
  _tuish_component_get_uint "$_id" total_items || return
  _items=$TUISH_COMPONENT_VALUE
  tuish_paginator_init "$_id" "$_items" "$_per_page"
}

# Confirmation dialog has explicit pending/confirmed/cancelled semantics.
tuish_confirm_init () {
  local _id=$1 _title=${2-} _message=${3-}
  tuish_actor_set "$_id" title "$_title" &&
  tuish_actor_set "$_id" message "$_message" &&
  tuish_actor_set "$_id" result pending
}
tuish_confirm_resolve () {
  local _id=$1 _result=$2
  case "$_result" in confirmed|cancelled) ;; *) return 2;; esac
  tuish_actor_get "$_id" result || return
  test "$TUISH_ACTOR_VALUE" = pending || return 1
  tuish_actor_set "$_id" result "$_result" &&
    tuish_actor_emit "$_id" "$_result" ''
}

# Declarative keymap: each binding is KEY:ACTION, comma-separated.
# Exact match wins; duplicate keys are rejected to avoid ambiguous precedence.
tuish_keymap_bind () {
  local _id=$1 _key=$2 _action=$3 _bindings _entry _existing _old_ifs
  case "$_key:$_action" in *','*|*'|'*|*'
'*) return 2;; esac
  test -n "$_key" && test -n "$_action" || return 2
  tuish_actor_get "$_id" bindings || _bindings=''
  _bindings=$TUISH_ACTOR_VALUE
  _old_ifs=$IFS; IFS=,
  for _entry in $_bindings; do
    _existing=${_entry%%:*}
    test "$_existing" = "$_key" && { IFS=$_old_ifs; return 3; }
  done
  IFS=$_old_ifs
  tuish_actor_set "$_id" bindings "${_bindings:+$_bindings,}$_key:$_action"
}
tuish_keymap_match () {
  local _id=$1 _key=$2 _bindings _entry
  tuish_actor_get "$_id" bindings || return 1
  _bindings=$TUISH_ACTOR_VALUE
  _old_ifs=$IFS; IFS=,
  for _entry in $_bindings; do
    if test "${_entry%%:*}" = "$_key"; then
      TUISH_KEYMAP_ACTION=${_entry#*:}; IFS=$_old_ifs; return 0
    fi
  done
  IFS=$_old_ifs
  TUISH_KEYMAP_ACTION=''
  return 1
}

# Contextual help is derived from the active keymap, never a stale copy.
tuish_help_from_keymap () {
  local _help_id=$1 _keymap_id=$2
  tuish_actor_get "$_keymap_id" bindings || return
  tuish_actor_set "$_help_id" bindings "$TUISH_ACTOR_VALUE"
}
tuish_help_toggle () {
  local _id=$1 _short
  tuish_actor_get "$_id" short_mode || _short=0
  _short=${TUISH_ACTOR_VALUE:-0}
  if test "$_short" = 1; then _short=0; else _short=1; fi
  tuish_actor_set "$_id" short_mode "$_short"
}
tuish_help_render () {
  local _id=$1 _bindings
  tuish_actor_get "$_id" bindings || return
  _bindings=$TUISH_ACTOR_VALUE
  tuish_actor_get "$_id" short_mode || :
  if test "${TUISH_ACTOR_VALUE:-0}" = 1; then
    printf '%s\n' "$_bindings" | awk -F, '{ for (i=1;i<=NF;i++) { split($i,a,":"); printf "%s ",a[1] } print "" }'
  else
    printf '%s\n' "$_bindings" | awk -F, '{ for (i=1;i<=NF;i++) { split($i,a,":"); printf "%s: %s%s",a[1],a[2],(i<NF ? "  " : "\n") } }'
  fi
}

# Spinner and focus cursor are deterministic: the event loop owns the tick cadence.
tuish_spinner_start () { tuish_actor_set "$1" running 1; }
tuish_spinner_stop () { tuish_actor_set "$1" running 0; }
tuish_spinner_tick () {
  local _id=$1 _frames=${2:-'|/-\\'} _index _length
  tuish_actor_get "$_id" running || return
  test "$TUISH_ACTOR_VALUE" = 1 || return 1
  _length=${#_frames}; test "$_length" -gt 0 || return 2
  _tuish_component_get_uint "$_id" frame_index || _index=0
  _index=${TUISH_COMPONENT_VALUE:-0}
  _index=$(( (_index + 1) % _length ))
  tuish_actor_set "$_id" frame_index "$_index"
  case "$_index" in
    0) _frame='|';; 1) _frame='/';; 2) _frame='-';; 3) _frame='\\';;
    *) _frame='|';;
  esac
  tuish_actor_set "$_id" frame "$_frame"
}
tuish_cursor_focus () { case "$2" in 0|1) tuish_actor_set "$1" focused "$2";; *) return 2;; esac; }
tuish_cursor_move () {
  local _id=$1 _position=$2
  _tuish_component_uint "$_position" || return 2
  tuish_actor_set "$_id" position "$_position"
}
tuish_cursor_tick () {
  local _id=$1 _visible
  tuish_actor_get "$_id" focused || return
  test "$TUISH_ACTOR_VALUE" = 1 || { tuish_actor_set "$_id" visible 0; return; }
  tuish_actor_get "$_id" visible || _visible=0
  _visible=${TUISH_ACTOR_VALUE:-0}
  if test "$_visible" = 1; then _visible=0; else _visible=1; fi
  tuish_actor_set "$_id" visible "$_visible"
}

# Timer receives monotonic milliseconds from the host/event loop; it never
# calls wall-clock date or starts a background process.
tuish_timer_start () {
  local _id=$1 _now=$2 _duration=$3
  _tuish_component_uint "$_now" && _tuish_component_uint "$_duration" || return 2
  tuish_actor_set "$_id" started_at_ms "$_now" &&
  tuish_actor_set "$_id" duration_ms "$_duration" &&
  tuish_actor_set "$_id" remaining_ms "$_duration" &&
  tuish_actor_set "$_id" running 1 &&
  tuish_actor_set "$_id" paused 0
}
tuish_timer_pause () {
  tuish_actor_get "$1" running || return
  test "$TUISH_ACTOR_VALUE" = 1 || return 1
  tuish_actor_set "$1" running 0 && tuish_actor_set "$1" paused 1
}
tuish_timer_resume () {
  tuish_actor_get "$1" paused || return
  test "$TUISH_ACTOR_VALUE" = 1 || return 1
  tuish_actor_set "$1" running 1 && tuish_actor_set "$1" paused 0
}
tuish_timer_tick () {
  local _id=$1 _delta=$2 _remaining
  _tuish_component_uint "$_delta" || return 2
  tuish_actor_get "$_id" running || return
  test "$TUISH_ACTOR_VALUE" = 1 || return 1
  _tuish_component_get_uint "$_id" remaining_ms || return
  _remaining=$(( TUISH_COMPONENT_VALUE - _delta ))
  test "$_remaining" -ge 0 || _remaining=0
  tuish_actor_set "$_id" remaining_ms "$_remaining" || return
  if test "$_remaining" -eq 0; then
    tuish_actor_set "$_id" running 0
    tuish_actor_emit "$_id" complete ''
  fi
}
tuish_timer_reset () {
  local _id=$1 _duration
  _tuish_component_get_uint "$_id" duration_ms || return
  _duration=$TUISH_COMPONENT_VALUE
  tuish_actor_set "$_id" remaining_ms "$_duration" &&
  tuish_actor_set "$_id" running 0 &&
  tuish_actor_set "$_id" paused 0
}
