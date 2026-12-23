extends RefCounted
## 终场铃 · LAST ENCORE — text language service.
##
## Chinese is the source language: every player-facing literal in the scripts
## and data tables stays Chinese. When the language setting is English this
## service looks the string up in i18n_en.gd. Strings that are assembled at run
## time (e.g. "%s  ·  已探索 %d / %d 间" % [...]) are matched against the same
## table as templates with the same % placeholders, and any Chinese fragment
## still left inside (names, glyphs) is replaced last.
## shortcut: one zh→en table only; add a backend here when a third language lands.

const EN_TABLE := preload("res://src/i18n_en.gd")
const LANG_ZH := "zh"
const LANG_EN := "en"

static var _lang := LANG_ZH
static var _ready := false
static var _exact: Dictionary = {}
static var _patterns: Array = []      # [[RegEx, english template], ...]
static var _plain_keys: Array = []    # Chinese fragments without placeholders, longest first
static var _cache: Dictionary = {}


static func set_lang(lang: String) -> void:
	var next: String = LANG_EN if lang == LANG_EN else LANG_ZH
	if next == _lang and _ready:
		return
	_lang = next
	_cache.clear()


static func lang() -> String:
	return _lang


static func _ensure() -> void:
	if _ready:
		return
	_ready = true
	_exact = EN_TABLE.EN
	for raw_key in _exact.keys():
		var key := String(raw_key)
		if _has_placeholder(key):
			var compiled: RegEx = _compile_pattern(key)
			if compiled != null:
				_patterns.append([compiled, String(_exact[raw_key]), key.length()])
		elif key.length() >= 2:
			_plain_keys.append(key)
	# Longer templates win, so "冷却 %.1f 秒" is tried before the bare "%.1f 秒".
	_patterns.sort_custom(func(a, b): return int(a[2]) > int(b[2]))
	_plain_keys.sort_custom(func(a, b): return a.length() > b.length())


static func t(s: String) -> String:
	if _lang != LANG_EN or s.is_empty():
		return s
	if _cache.has(s):
		return String(_cache[s])
	_ensure()
	var out: String = s
	if _exact.has(out):
		out = String(_exact[out])
	else:
		# Dynamic strings: substitute matching templates first, then any
		# Chinese fragments that were captured inside the placeholder.
		var guard := 0
		while guard < 3:
			guard += 1
			var hit := false
			for p in _patterns:
				var m: RegExMatch = (p[0] as RegEx).search(out)
				if m != null:
					var filled: String = _fill(String(p[1]), m)
					out = out.substr(0, m.get_start()) + filled + out.substr(m.get_end())
					hit = true
					break
			if not hit:
				break
		for key in _plain_keys:
			if out.find(key) != -1:
				out = out.replace(key, String(_exact[key]))
	_cache[s] = out
	_cache[out] = out
	return out


static func _has_placeholder(s: String) -> bool:
	var i := 0
	var n := s.length()
	while i < n:
		if s[i] == "%":
			if _spec_end(s, i) > 0:
				return true
		i += 1
	return false


## Returns the index just past a %-placeholder starting at `i`, or -1 when the
## percent sign is just a literal (e.g. "18%").
static func _spec_end(s: String, i: int) -> int:
	var n := s.length()
	if i + 1 >= n:
		return -1
	if s[i + 1] == "%":
		return i + 2
	var j := i + 1
	while j < n and "+-0123456789.".find(s[j]) != -1:
		j += 1
	if j < n and "dsfxoc".find(s[j]) != -1:
		return j + 1
	return -1


static func _compile_pattern(zh: String) -> RegEx:
	# A template becomes a regex with one capture group per placeholder.
	var rx := ""
	var i := 0
	var n := zh.length()
	while i < n:
		var ch: String = zh[i]
		if ch == "%":
			var end_i: int = _spec_end(zh, i)
			if end_i > 0:
				if zh[i + 1] == "%":
					rx += "%"
				elif zh[end_i - 1] == "s":
					# A placeholder at the very end must be greedy, otherwise the
					# lazy group settles for an empty string and the tail leaks.
					rx += "(.*)" if end_i >= n else "(.*?)"
				else:
					rx += "(-?[0-9]+(?:\\.[0-9]+)?)"
				i = end_i
				continue
		if "\\.^$*+?()[]{}|".find(ch) != -1:
			rx += "\\" + ch
		else:
			rx += ch
		i += 1
	var re := RegEx.new()
	if re.compile(rx) != OK:
		return null
	return re


static func _fill(template: String, m: RegExMatch) -> String:
	var out := ""
	var i := 0
	var n := template.length()
	var gi := 1
	while i < n:
		var ch: String = template[i]
		if ch == "%":
			var end_i: int = _spec_end(template, i)
			if end_i > 0:
				if template[i + 1] == "%":
					out += "%"
				else:
					if gi <= m.get_group_count():
						out += m.get_string(gi)
					gi += 1
				i = end_i
				continue
		out += ch
		i += 1
	return out
