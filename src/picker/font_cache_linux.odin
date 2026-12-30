#+build linux
package picker

import "core:c"
import "core:dynlib"
import "core:os"
import "core:strconv"
import "core:strings"
import "onaz:gfx/text"

// Font_Fingerprint identifies the emoji font file state used to validate tile caches.
Font_Fingerprint :: struct {
	size:     i64,
	mtime_ns: i64,
}

// Cached_Font stores one resolved font file path and stat fingerprint.
@(private)
Cached_Font :: struct {
	path:     string,
	index:    i32,
	size:     i64,
	mtime_ns: i64,
}

// Font_Cache holds the resolved UI and emoji font entries.
@(private)
Font_Cache :: struct {
	ui:    Cached_Font,
	emoji: Cached_Font,
}

// Mini_Fc loads only the fontconfig symbols needed on a cache miss.
@(private)
Mini_Fc :: struct {
	__handle:                 dynlib.Library,
	FcInitLoadConfigAndFonts: proc "c" () -> rawptr,
	FcNameParse:              proc "c" (_: cstring) -> rawptr,
	FcConfigSubstitute:       proc "c" (_: rawptr, _: rawptr, _: c.int) -> c.int,
	FcDefaultSubstitute:      proc "c" (_: rawptr),
	FcFontMatch:              proc "c" (_: rawptr, _: rawptr, _: ^c.int) -> rawptr,
	FcPatternGetString:       proc "c" (_: rawptr, _: cstring, _: c.int, _: ^cstring) -> c.int,
	FcPatternGetInteger:      proc "c" (_: rawptr, _: cstring, _: c.int, _: ^c.int) -> c.int,
	FcPatternDestroy:         proc "c" (_: rawptr),
	FcConfigDestroy:          proc "c" (_: rawptr),
	FcFini:                   proc "c" (),
}

@(private = "file")
g_ft_get_char_index: proc "c" (_: ^text.FT_Face, _: u32) -> u32

// ft_charset_has_char adapts FT_Get_Char_Index to the FcCharSetHasChar slot.
@(private = "file")
ft_charset_has_char :: proc "c" (charset: rawptr, ucs4: u32) -> c.int {
	if charset == nil || g_ft_get_char_index == nil {
		return 0
	}
	return 1 if g_ft_get_char_index((^text.FT_Face)(charset), ucs4) != 0 else 0
}

// default_font_cache_path returns $XDG_CACHE_HOME/omoji/fonts or ~/.cache/omoji/fonts.
@(private, require_results)
default_font_cache_path :: proc(allocator := context.allocator) -> (string, bool) {
	if xdg, ok := os.lookup_env("XDG_CACHE_HOME", context.temp_allocator); ok && len(xdg) > 0 {
		path, err := os.join_path({xdg, "omoji", "fonts"}, allocator)
		if err != nil {
			return "", false
		}
		return path, true
	}
	if home, ok := os.lookup_env("HOME", context.temp_allocator); ok && len(home) > 0 {
		path, err := os.join_path({home, ".cache", "omoji", "fonts"}, allocator)
		if err != nil {
			return "", false
		}
		return path, true
	}
	return "", false
}

// default_tile_cache_path returns $XDG_CACHE_HOME/omoji/tiles.bin or ~/.cache/omoji/tiles.bin.
@(private, require_results)
default_tile_cache_path :: proc(allocator := context.allocator) -> (string, bool) {
	if xdg, ok := os.lookup_env("XDG_CACHE_HOME", context.temp_allocator); ok && len(xdg) > 0 {
		path, err := os.join_path({xdg, "omoji", "tiles.bin"}, allocator)
		if err != nil {
			return "", false
		}
		return path, true
	}
	if home, ok := os.lookup_env("HOME", context.temp_allocator); ok && len(home) > 0 {
		path, err := os.join_path({home, ".cache", "omoji", "tiles.bin"}, allocator)
		if err != nil {
			return "", false
		}
		return path, true
	}
	return "", false
}

// FONT_CACHE_HEADER versions the font path cache so UI font changes invalidate old entries.
@(private)
FONT_CACHE_HEADER :: "OMJF\t2"

// format_font_cache serializes the cache header plus ui and emoji font entries.
@(private, require_results)
format_font_cache :: proc(fc: Font_Cache, allocator := context.allocator) -> (string, bool) {
	sb, err := strings.builder_make(allocator)
	if err != nil {
		return "", false
	}
	strings.write_string(&sb, FONT_CACHE_HEADER)
	strings.write_byte(&sb, '\n')
	write_cached_font_line(&sb, fc.ui)
	write_cached_font_line(&sb, fc.emoji)
	return strings.to_string(sb), true
}

@(private)
write_cached_font_line :: proc(sb: ^strings.Builder, f: Cached_Font) {
	num_buf: [24]u8
	strings.write_string(sb, f.path)
	strings.write_byte(sb, '\t')
	strings.write_string(sb, strconv.write_int(num_buf[:], i64(f.index), 10))
	strings.write_byte(sb, '\t')
	strings.write_string(sb, strconv.write_int(num_buf[:], f.size, 10))
	strings.write_byte(sb, '\t')
	strings.write_string(sb, strconv.write_int(num_buf[:], f.mtime_ns, 10))
	strings.write_byte(sb, '\n')
}

// parse_font_cache parses the versioned header plus two TSV lines into Font_Cache.
@(private, require_results)
parse_font_cache :: proc(data: string) -> (fc: Font_Cache, ok: bool) {
	rest := strings.trim_right(data, "\r\n")
	nl0 := strings.index_byte(rest, '\n')
	if nl0 <= 0 || nl0 + 1 >= len(rest) {
		return {}, false
	}
	header := strings.trim_right(rest[:nl0], "\r")
	if header != FONT_CACHE_HEADER {
		return {}, false
	}
	body := rest[nl0 + 1:]
	nl := strings.index_byte(body, '\n')
	if nl <= 0 || nl + 1 >= len(body) {
		return {}, false
	}
	line1 := body[:nl]
	line2 := body[nl + 1:]
	if strings.index_byte(line2, '\n') >= 0 {
		return {}, false
	}
	fc.ui = parse_cached_font_line(line1) or_return
	fc.emoji = parse_cached_font_line(line2) or_return
	return fc, true
}

@(private, require_results)
parse_cached_font_line :: proc(line: string) -> (f: Cached_Font, ok: bool) {
	s := strings.trim_right(line, "\r")
	t1 := strings.index_byte(s, '\t')
	if t1 <= 0 {
		return {}, false
	}
	path := s[:t1]
	r1 := s[t1 + 1:]
	t2 := strings.index_byte(r1, '\t')
	if t2 <= 0 {
		return {}, false
	}
	idx_val, idx_ok := strconv.parse_i64(r1[:t2], 10)
	if !idx_ok || idx_val < 0 || idx_val > i64(max(i32)) {
		return {}, false
	}
	r2 := r1[t2 + 1:]
	t3 := strings.index_byte(r2, '\t')
	if t3 <= 0 {
		return {}, false
	}
	size_val, size_ok := strconv.parse_i64(r2[:t3], 10)
	if !size_ok || size_val <= 0 {
		return {}, false
	}
	mtime_val, mtime_ok := strconv.parse_i64(r2[t3 + 1:], 10)
	if !mtime_ok {
		return {}, false
	}
	return Cached_Font{
		path     = path,
		index    = i32(idx_val),
		size     = size_val,
		mtime_ns = mtime_val,
	}, true
}

// cached_font_valid checks that the cached file still exists with matching size and mtime.
@(private, require_results)
cached_font_valid :: proc(f: Cached_Font) -> bool {
	if len(f.path) == 0 || f.size <= 0 {
		return false
	}
	fi, err := os.stat(f.path, context.temp_allocator)
	if err != nil {
		return false
	}
	defer os.file_info_delete(fi, context.temp_allocator)
	return fi.size == f.size && fi.modification_time._nsec == f.mtime_ns
}

// load_cached_fonts reads and validates the cached UI and emoji font entries.
@(private, require_results)
load_cached_fonts :: proc(cache_path: string) -> (fc: Font_Cache, ok: bool) {
	raw, err := os.read_entire_file(cache_path, context.temp_allocator)
	if err != nil {
		return {}, false
	}
	parsed := parse_font_cache(string(raw)) or_return
	if !cached_font_valid(parsed.ui) || !cached_font_valid(parsed.emoji) {
		return {}, false
	}
	return parsed, true
}

// save_font_cache writes the resolved font cache atomically via <path>.tmp.
@(private)
save_font_cache :: proc(cache_path: string, fc: Font_Cache) {
	parent := os.dir(cache_path)
	if parent != "" && parent != "." {
		if err := os.make_directory_all(parent); err != nil && err != .Exist {
			return
		}
	}
	body, ok := format_font_cache(fc, context.temp_allocator)
	if !ok {
		return
	}
	tmp_path, err := strings.concatenate({cache_path, ".tmp"}, context.temp_allocator)
	if err != nil {
		return
	}
	if os.write_entire_file(tmp_path, transmute([]byte)body) != nil {
		_ = os.remove(tmp_path)
		return
	}
	if os.rename(tmp_path, cache_path) != nil {
		_ = os.remove(tmp_path)
	}
}

// resolve_fonts_transient runs fontconfig briefly to resolve sans-serif and emoji, then unloads it.
@(private, require_results)
resolve_fonts_transient :: proc(allocator := context.allocator) -> (fc: Font_Cache, ok: bool) {
	lib: Mini_Fc
	n, _ := dynlib.initialize_symbols(&lib, "libfontconfig.so.1")
	if n != 10 ||
	   lib.FcInitLoadConfigAndFonts == nil ||
	   lib.FcNameParse == nil ||
	   lib.FcConfigSubstitute == nil ||
	   lib.FcDefaultSubstitute == nil ||
	   lib.FcFontMatch == nil ||
	   lib.FcPatternGetString == nil ||
	   lib.FcPatternGetInteger == nil ||
	   lib.FcPatternDestroy == nil ||
	   lib.FcConfigDestroy == nil ||
	   lib.FcFini == nil {
		if lib.__handle != nil {
			_ = dynlib.unload_library(lib.__handle)
		}
		return {}, false
	}
	defer {
		lib.FcFini()
		_ = dynlib.unload_library(lib.__handle)
	}

	cfg := lib.FcInitLoadConfigAndFonts()
	if cfg == nil {
		return {}, false
	}
	defer lib.FcConfigDestroy(cfg)

	fc.ui = match_one_font(&lib, cfg, "Geist,Inter,sans-serif", allocator) or_return
	emoji_f, e_ok := match_one_font(&lib, cfg, "emoji", allocator)
	if !e_ok {
		delete(fc.ui.path, allocator)
		return {}, false
	}
	fc.emoji = emoji_f
	return fc, true
}

@(private, require_results)
match_one_font :: proc(
	lib: ^Mini_Fc,
	cfg: rawptr,
	query: cstring,
	allocator: type_of(context.allocator),
) -> (
	f: Cached_Font,
	ok: bool,
) {
	pat := lib.FcNameParse(query)
	if pat == nil {
		return {}, false
	}
	defer lib.FcPatternDestroy(pat)
	if lib.FcConfigSubstitute(cfg, pat, 0) == 0 {
		return {}, false
	}
	lib.FcDefaultSubstitute(pat)

	result: c.int
	match := lib.FcFontMatch(cfg, pat, &result)
	if match == nil {
		return {}, false
	}
	defer lib.FcPatternDestroy(match)

	file_cstr: cstring
	index: c.int
	if lib.FcPatternGetString(match, "file", 0, &file_cstr) != 0 ||
	   lib.FcPatternGetInteger(match, "index", 0, &index) != 0 ||
	   file_cstr == nil {
		return {}, false
	}

	src_path := string(file_cstr)
	fi, serr := os.stat(src_path, context.temp_allocator)
	if serr != nil {
		return {}, false
	}
	defer os.file_info_delete(fi, context.temp_allocator)

	path_copy, perr := strings.clone(src_path, allocator)
	if perr != nil {
		return {}, false
	}
	return Cached_Font{
		path     = path_copy,
		index    = i32(index),
		size     = fi.size,
		mtime_ns = fi.modification_time._nsec,
	}, true
}

// init_engine_direct initializes FreeType + HarfBuzz and registers only UI + emoji fonts.
@(private, require_results)
init_engine_direct :: proc(
	eng: ^text.Engine,
	fc: Font_Cache,
	allocator: type_of(context.allocator),
) -> text.Error {
	eng^ = {}
	eng.allocator = allocator
	eng.shape_line = make([dynamic]u8, allocator) or_return
	for i in 0 ..< len(eng.shape_out) {
		eng.shape_out[i] = make([dynamic]text.Shaped_Glyph, allocator) or_return
	}
	ok := false
	defer if !ok {
		text.unload(eng)
	}

	n, _ := dynlib.initialize_symbols(&eng.ft, "libfreetype.so.6")
	if n < 0 {
		return text.Text_Error.Library_Missing
	}
	if n != 12 ||
	   eng.ft.FT_Init_FreeType == nil ||
	   eng.ft.FT_Done_FreeType == nil ||
	   eng.ft.FT_New_Face == nil ||
	   eng.ft.FT_Done_Face == nil ||
	   eng.ft.FT_Select_Size == nil ||
	   eng.ft.FT_Set_Pixel_Sizes == nil ||
	   eng.ft.FT_Load_Glyph == nil ||
	   eng.ft.FT_Render_Glyph == nil ||
	   eng.ft.FT_New_Memory_Face == nil ||
	   eng.ft.FT_Get_Char_Index == nil ||
	   eng.ft.FT_Get_Multi_Master == nil ||
	   eng.ft.FT_Set_Var_Design_Coordinates == nil {
		return text.Text_Error.Symbol_Missing
	}

	n, _ = dynlib.initialize_symbols(&eng.hb, "libharfbuzz.so.0")
	if n < 0 {
		return text.Text_Error.Library_Missing
	}
	if n < 13 ||
	   eng.hb.hb_buffer_create == nil ||
	   eng.hb.hb_buffer_destroy == nil ||
	   eng.hb.hb_buffer_clear_contents == nil ||
	   eng.hb.hb_buffer_add_utf8 == nil ||
	   eng.hb.hb_buffer_guess_segment_properties == nil ||
	   eng.hb.hb_buffer_set_script == nil ||
	   eng.hb.hb_buffer_set_direction == nil ||
	   eng.hb.hb_buffer_get_glyph_infos == nil ||
	   eng.hb.hb_buffer_get_glyph_positions == nil ||
	   eng.hb.hb_shape == nil ||
	   eng.hb.hb_ft_font_create_referenced == nil ||
	   eng.hb.hb_ft_font_changed == nil ||
	   eng.hb.hb_font_destroy == nil {
		return text.Text_Error.Symbol_Missing
	}

	eng.fonts = make([dynamic]text.Font, 0, 2, allocator) or_return
	if eng.ft.FT_Init_FreeType(&eng.library) != 0 {
		return text.Text_Error.Face_Failed
	}
	eng.buffer = eng.hb.hb_buffer_create()
	if eng.buffer == nil {
		return text.Text_Error.Shape_Failed
	}
	eng.cache = make(map[text.Glyph_Key]text.Glyph, allocator = allocator)
	eng.gray = make([dynamic]u8, allocator) or_return
	eng.color_pixels = make([dynamic]u32, allocator) or_return
	eng.px = 16
	eng.loaded = true

	g_ft_get_char_index = eng.ft.FT_Get_Char_Index
	eng.fc.FcCharSetHasChar = ft_charset_has_char

	ui_id := text.register_font_file(eng, "", fc.ui.path, 400, false, fc.ui.index) or_return
	if int(ui_id) < len(eng.fonts) && eng.fonts[ui_id].face != nil {
		eng.fonts[ui_id].charset = rawptr(eng.fonts[ui_id].face)
	}

	emoji_id := text.register_font_file(
		eng,
		"emoji",
		fc.emoji.path,
		400,
		false,
		fc.emoji.index,
	) or_return
	if int(emoji_id) < len(eng.fonts) && eng.fonts[emoji_id].face != nil {
		eng.fonts[emoji_id].emoji = true
		eng.fonts[emoji_id].charset = rawptr(eng.fonts[emoji_id].face)
	}

	ok = true
	return nil
}

// load_text_engine loads UI and emoji fonts via cache without keeping fontconfig resident.
@(require_results)
load_text_engine :: proc(
	eng: ^text.Engine,
	allocator := context.allocator,
) -> (
	fp: Font_Fingerprint,
	err: text.Error,
) {
	cache_path, has_cache := default_font_cache_path(context.temp_allocator)
	fc: Font_Cache
	have_fc := false
	if has_cache {
		fc, have_fc = load_cached_fonts(cache_path)
	}
	if !have_fc {
		resolved, ok := resolve_fonts_transient(context.temp_allocator)
		if ok {
			fc = resolved
			have_fc = true
			if has_cache {
				save_font_cache(cache_path, fc)
			}
		}
	}
	if have_fc {
		if init_engine_direct(eng, fc, allocator) == nil {
			return Font_Fingerprint{size = fc.emoji.size, mtime_ns = fc.emoji.mtime_ns}, nil
		}
		text.unload(eng)
	}
	return {}, text.load(eng, allocator)
}
