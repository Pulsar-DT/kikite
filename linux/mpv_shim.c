#define _GNU_SOURCE
#include <dlfcn.h>
#include <stddef.h>

typedef int (*mpv_set_option_string_fn)(void *ctx, const char *name, const char *data);
typedef int (*mpv_initialize_fn)(void *ctx);

/*
 * Intercepts mpv_initialize before libmpv boots its embedded LuaJIT scripting
 * engine. Bundled AppImage builds can otherwise SIGSEGV inside
 * libluajit-5.1.so.2 (lua/select, lua/ytdl_hook) on track end/skip.
 */
int mpv_initialize(void *ctx) {
  mpv_set_option_string_fn set_opt =
      (mpv_set_option_string_fn)dlsym(RTLD_NEXT, "mpv_set_option_string");
  mpv_initialize_fn real_init =
      (mpv_initialize_fn)dlsym(RTLD_NEXT, "mpv_initialize");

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
  }

  return real_init(ctx);
}
