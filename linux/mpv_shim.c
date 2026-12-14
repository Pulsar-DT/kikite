#define _GNU_SOURCE
#include <dlfcn.h>
#include <stddef.h>

typedef int (*mpv_set_option_string_fn)(void *ctx, const char *name, const char *data);
typedef int (*mpv_initialize_fn)(void *ctx);

static void *resolve_mpv_symbol(const char *symbol) {
  void *sym = dlsym(RTLD_NEXT, symbol);
  if (sym) {
    return sym;
  }
  static void *fallback_handle = NULL;
  void *handle = __atomic_load_n(&fallback_handle, __ATOMIC_ACQUIRE);
  if (!handle) {
    handle = dlopen("libmpv.so.2", RTLD_LAZY | RTLD_NOLOAD);
    if (!handle) {
      handle = dlopen("libmpv.so.2", RTLD_LAZY | RTLD_LOCAL);
    }
    if (!handle) {
      handle = dlopen("libmpv.so.1", RTLD_LAZY | RTLD_LOCAL);
    }
    if (!handle) {
      handle = dlopen("libmpv.so", RTLD_LAZY | RTLD_LOCAL);
    }
    if (handle) {
      __atomic_store_n(&fallback_handle, handle, __ATOMIC_RELEASE);
    }
  }
  return handle ? dlsym(handle, symbol) : NULL;
}

/*
 * Intercepts mpv_initialize before libmpv boots its embedded LuaJIT scripting
 * engine. Bundled AppImage builds can otherwise SIGSEGV inside
 * libluajit-5.1.so.2 (lua/select, lua/ytdl_hook, lua/positioning, etc.) when
 * LuaJIT interacts with libflutter_linux_gtk.so's exported symbols.
 */
int mpv_initialize(void *ctx) {
  mpv_set_option_string_fn set_opt =
      (mpv_set_option_string_fn)resolve_mpv_symbol("mpv_set_option_string");
  mpv_initialize_fn real_init =
      (mpv_initialize_fn)resolve_mpv_symbol("mpv_initialize");

  if (!real_init) {
    return -20; /* MPV_ERROR_GENERIC */
  }

  if (set_opt) {
    set_opt(ctx, "config", "no");
    set_opt(ctx, "osc", "no");
    set_opt(ctx, "ytdl", "no");
    set_opt(ctx, "load-scripts", "no");
    set_opt(ctx, "load-select", "no");
    set_opt(ctx, "load-positioning", "no");
    set_opt(ctx, "load-context-menu", "no");
    set_opt(ctx, "load-stats-overlay", "no");
    set_opt(ctx, "load-console", "no");
    set_opt(ctx, "load-auto-profiles", "no");
    set_opt(ctx, "load-commands", "no");
    set_opt(ctx, "input-builtin-bindings", "no");
    set_opt(ctx, "input-builtin-dragging", "no");
    set_opt(ctx, "input-builtin-drag-and-drop", "no");
  }

  return real_init(ctx);
}
