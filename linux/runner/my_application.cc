#include "my_application.h"

#include <flutter_linux/flutter_linux.h>
#include <glib/gstdio.h>

#include "flutter/generated_plugin_registrant.h"

static gchar* frameless_pref_path() {
  const gchar* cfg_dir = g_get_user_config_dir();
  if (cfg_dir == nullptr || cfg_dir[0] == '\0') {
    return nullptr;
  }
  return g_build_filename(cfg_dir, "kikite", "frameless", nullptr);
}

static gboolean read_frameless_pref() {
  g_autofree gchar* path = frameless_pref_path();
  if (path == nullptr) {
    return FALSE;
  }
  g_autofree gchar* contents = nullptr;
  if (!g_file_get_contents(path, &contents, nullptr, nullptr) ||
      contents == nullptr) {
    return FALSE;
  }
  return contents[0] == '1';
}

static void write_frameless_pref(gboolean frameless) {
  g_autofree gchar* path = frameless_pref_path();
  if (path == nullptr) {
    return;
  }
  g_autofree gchar* dir = g_path_get_dirname(path);
  g_mkdir_with_parents(dir, 0700);
  g_file_set_contents(path, frameless ? "1" : "0", 1, nullptr);
}

static gchar* transparent_pref_path() {
  const gchar* cfg_dir = g_get_user_config_dir();
  if (cfg_dir == nullptr || cfg_dir[0] == '\0') {
    return nullptr;
  }
  return g_build_filename(cfg_dir, "kikite", "transparent", nullptr);
}

static gboolean read_transparent_pref() {
  g_autofree gchar* path = transparent_pref_path();
  if (path == nullptr) {
    return FALSE;
  }
  g_autofree gchar* contents = nullptr;
  if (!g_file_get_contents(path, &contents, nullptr, nullptr) ||
      contents == nullptr) {
    return FALSE;
  }
  return contents[0] == '1';
}

static void write_transparent_pref(gboolean transparent) {
  g_autofree gchar* path = transparent_pref_path();
  if (path == nullptr) {
    return;
  }
  g_autofree gchar* dir = g_path_get_dirname(path);
  g_mkdir_with_parents(dir, 0700);
  g_file_set_contents(path, transparent ? "1" : "0", 1, nullptr);
}

struct _MyApplication {
  GtkApplication parent_instance;
  char** dart_entrypoint_arguments;
  GtkWindow* main_window;
  FlView* view;
  GtkGesture* capture_press_gesture;
  GtkEventController* capture_motion_controller;
  const gchar* active_resize_cursor;
  FlMethodChannel* window_channel;
  FlMethodChannel* deeplink_channel;
  gboolean is_frameless;
  gboolean is_transparent;
  gboolean is_always_on_top;
  gboolean is_mini_player;
  gboolean has_saved_mini_bounds;
  gboolean saved_mini_maximized;
  gboolean saved_mini_always_on_top;
  gint saved_mini_x;
  gint saved_mini_y;
  gint saved_mini_width;
  gint saved_mini_height;
  gboolean minimize_to_tray;
  gboolean suppress_native_tray_icon;
  gboolean quitting;
  gchar* tray_now_playing;
  gboolean tray_has_track;
  gboolean tray_playing;
  gboolean tray_is_starred;
#pragma GCC diagnostic push
#pragma GCC diagnostic ignored "-Wdeprecated-declarations"
  GtkStatusIcon* tray_icon;
#pragma GCC diagnostic pop
  guint32 last_button_press_time;
  gint last_button_press_root_x;
  gint last_button_press_root_y;
  guint last_button_press_button;
};

G_DEFINE_TYPE(MyApplication, my_application, GTK_TYPE_APPLICATION)

static constexpr gdouble kResizeBorder = 8.0;

static void update_resize_cursor(MyApplication* self,
                                 const gchar* cursor_name) {
  if (self->main_window == nullptr) {
    return;
  }
  GdkWindow* gdk_win = gtk_widget_get_window(GTK_WIDGET(self->main_window));
  if (gdk_win == nullptr) {
    return;
  }
  if (g_strcmp0(self->active_resize_cursor, cursor_name) == 0) {
    return;
  }
  self->active_resize_cursor = cursor_name;
  if (cursor_name == nullptr) {
    gdk_window_set_cursor(gdk_win, nullptr);
  } else {
    GdkDisplay* display = gdk_window_get_display(gdk_win);
    if (display != nullptr) {
      g_autoptr(GdkCursor) cursor =
          gdk_cursor_new_from_name(display, cursor_name);
      gdk_window_set_cursor(gdk_win, cursor);
    }
  }
}

static void window_capture_motion_cb(GtkEventControllerMotion* controller,
                                     gdouble x,
                                     gdouble y,
                                     gpointer user_data) {
  MyApplication* self = MY_APPLICATION(user_data);
  if (self->main_window == nullptr) {
    return;
  }
  GdkWindow* gdk_win = gtk_widget_get_window(GTK_WIDGET(self->main_window));
  gboolean is_max_or_fs =
      gdk_win != nullptr &&
      (gdk_window_get_state(gdk_win) &
       (GDK_WINDOW_STATE_MAXIMIZED | GDK_WINDOW_STATE_FULLSCREEN)) != 0;
  if (is_max_or_fs) {
    update_resize_cursor(self, nullptr);
    return;
  }

  GtkAllocation alloc;
  gtk_widget_get_allocation(GTK_WIDGET(self->main_window), &alloc);
  const gboolean left = x < kResizeBorder;
  const gboolean right = x >= alloc.width - kResizeBorder;
  const gboolean top = self->is_frameless && (y < kResizeBorder);
  const gboolean bottom = y >= alloc.height - kResizeBorder;

  const gchar* cursor_name = nullptr;
  if ((top && left) || (bottom && right)) {
    cursor_name = "nwse-resize";
  } else if ((top && right) || (bottom && left)) {
    cursor_name = "nesw-resize";
  } else if (left || right) {
    cursor_name = "ew-resize";
  } else if (top || bottom) {
    cursor_name = "ns-resize";
  }
  update_resize_cursor(self, cursor_name);
}

static void window_capture_leave_cb(GtkEventControllerMotion* controller,
                                    gpointer user_data) {
  MyApplication* self = MY_APPLICATION(user_data);
  update_resize_cursor(self, nullptr);
}

// Capture-phase press handler attached to the top-level GtkWindow so we see
// pointer presses BEFORE FlView's internal children consume them. On Wayland,
// this ensures we always record a valid recent input timestamp/serial for
// startDrag and initiate edge/corner resizing immediately with a live serial.
static void window_capture_press_cb(GtkGestureMultiPress* gesture,
                                    gint n_press,
                                    gdouble x,
                                    gdouble y,
                                    gpointer user_data) {
  MyApplication* self = MY_APPLICATION(user_data);
  GdkEventSequence* seq =
      gtk_gesture_single_get_current_sequence(GTK_GESTURE_SINGLE(gesture));
  const GdkEvent* raw =
      gtk_gesture_get_last_event(GTK_GESTURE(gesture), seq);
  if (raw == nullptr || raw->type != GDK_BUTTON_PRESS) {
    return;
  }
  const GdkEventButton* event = &raw->button;
  self->last_button_press_time = event->time;
  self->last_button_press_root_x = static_cast<gint>(event->x_root);
  self->last_button_press_root_y = static_cast<gint>(event->y_root);
  self->last_button_press_button = event->button;

  if (event->button == 1 && n_press == 1 && self->main_window != nullptr) {
    GdkWindow* gdk_win = gtk_widget_get_window(GTK_WIDGET(self->main_window));
    gboolean is_max_or_fs =
        gdk_win != nullptr &&
        (gdk_window_get_state(gdk_win) &
         (GDK_WINDOW_STATE_MAXIMIZED | GDK_WINDOW_STATE_FULLSCREEN)) != 0;
    if (!is_max_or_fs) {
      GtkAllocation alloc;
      gtk_widget_get_allocation(GTK_WIDGET(self->main_window), &alloc);
      const gboolean left = x < kResizeBorder;
      const gboolean right = x >= alloc.width - kResizeBorder;
      const gboolean top = self->is_frameless && (y < kResizeBorder);
      const gboolean bottom = y >= alloc.height - kResizeBorder;

      if (left || right || top || bottom) {
        GdkWindowEdge edge;
        if (top && left) {
          edge = GDK_WINDOW_EDGE_NORTH_WEST;
        } else if (top && right) {
          edge = GDK_WINDOW_EDGE_NORTH_EAST;
        } else if (bottom && left) {
          edge = GDK_WINDOW_EDGE_SOUTH_WEST;
        } else if (bottom && right) {
          edge = GDK_WINDOW_EDGE_SOUTH_EAST;
        } else if (left) {
          edge = GDK_WINDOW_EDGE_WEST;
        } else if (right) {
          edge = GDK_WINDOW_EDGE_EAST;
        } else if (top) {
          edge = GDK_WINDOW_EDGE_NORTH;
        } else {
          edge = GDK_WINDOW_EDGE_SOUTH;
        }
        gtk_gesture_set_state(GTK_GESTURE(gesture), GTK_EVENT_SEQUENCE_CLAIMED);
        gtk_window_begin_resize_drag(
            self->main_window, edge, static_cast<gint>(event->button),
            static_cast<gint>(event->x_root), static_cast<gint>(event->y_root),
            event->time);
      }
    }
  }
}

static void apply_frameless_titlebar(GtkWindow* window, gboolean frameless) {
  if (frameless) {
    // Setting a 0px empty titlebar widget before realize/map forces GTK3's
    // Wayland backend to request CLIENT_SIDE mode via zxdg_toplevel_decoration_v1
    // (so KDE KWin drops its server-side titlebar), while set_decorated(FALSE)
    // suppresses GTK's own CSD chrome.
    GtkWidget* empty_bar = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 0);
    gtk_widget_set_size_request(empty_bar, 0, 0);
    gtk_widget_show(empty_bar);
    gtk_window_set_titlebar(window, empty_bar);
    gtk_window_set_decorated(window, FALSE);
  } else {
    gtk_window_set_titlebar(window, nullptr);
    gtk_window_set_decorated(window, TRUE);
  }
}

static gboolean window_state_event_cb(GtkWidget* widget,
                                      GdkEventWindowState* event,
                                      gpointer user_data) {
  MyApplication* self = MY_APPLICATION(user_data);
  if ((event->changed_mask & GDK_WINDOW_STATE_MAXIMIZED) != 0 &&
      self->window_channel != nullptr) {
    gboolean is_max =
        (event->new_window_state & GDK_WINDOW_STATE_MAXIMIZED) != 0;
    g_autoptr(FlValue) arg = fl_value_new_bool(is_max);
    fl_method_channel_invoke_method(self->window_channel, "onMaximizedChanged",
                                    arg, nullptr, nullptr, nullptr);
  }
  return FALSE;
}

static void destroy_tray_icon(MyApplication* self) {
#pragma GCC diagnostic push
#pragma GCC diagnostic ignored "-Wdeprecated-declarations"
  if (self->tray_icon != nullptr) {
    gtk_status_icon_set_visible(self->tray_icon, FALSE);
    g_clear_object(&self->tray_icon);
  }
#pragma GCC diagnostic pop
}

static void emit_visibility_changed(MyApplication* self, gboolean visible) {
  if (self->window_channel == nullptr) {
    return;
  }
  g_autoptr(FlValue) arg = fl_value_new_bool(visible);
  fl_method_channel_invoke_method(self->window_channel, "onVisibilityChanged",
                                  arg, nullptr, nullptr, nullptr);
}

static gboolean toggle_window_visibility(MyApplication* self) {
  if (self->main_window == nullptr) {
    return FALSE;
  }
  if (gtk_widget_get_visible(GTK_WIDGET(self->main_window))) {
    gtk_widget_hide(GTK_WIDGET(self->main_window));
    emit_visibility_changed(self, FALSE);
    return FALSE;
  } else {
    gtk_widget_show(GTK_WIDGET(self->main_window));
    gtk_window_present(self->main_window);
    if (self->view != nullptr) {
      gtk_widget_queue_draw(GTK_WIDGET(self->view));
    }
    emit_visibility_changed(self, TRUE);
    return TRUE;
  }
}

static void invoke_tray_command(MyApplication* self, const gchar* command) {
  if (self->window_channel == nullptr) {
    return;
  }
  g_autoptr(FlValue) arg = fl_value_new_string(command);
  fl_method_channel_invoke_method(self->window_channel, "onTrayCommand", arg,
                                  nullptr, nullptr, nullptr);
}

static void tray_menu_toggle_cb(GtkMenuItem* item, gpointer user_data) {
  toggle_window_visibility(MY_APPLICATION(user_data));
}

static void tray_menu_play_pause_cb(GtkMenuItem* item, gpointer user_data) {
  invoke_tray_command(MY_APPLICATION(user_data), "playPause");
}

static void tray_menu_previous_cb(GtkMenuItem* item, gpointer user_data) {
  invoke_tray_command(MY_APPLICATION(user_data), "previous");
}

static void tray_menu_next_cb(GtkMenuItem* item, gpointer user_data) {
  invoke_tray_command(MY_APPLICATION(user_data), "next");
}

static void tray_menu_toggle_favorite_cb(GtkMenuItem* item,
                                         gpointer user_data) {
  invoke_tray_command(MY_APPLICATION(user_data), "toggleFavorite");
}

static void tray_menu_quit_cb(GtkMenuItem* item, gpointer user_data) {
  MyApplication* self = MY_APPLICATION(user_data);
  self->quitting = TRUE;
  destroy_tray_icon(self);
  if (self->window_channel != nullptr) {
    invoke_tray_command(self, "quit");
  } else {
    g_application_quit(G_APPLICATION(self));
  }
}

#pragma GCC diagnostic push
#pragma GCC diagnostic ignored "-Wdeprecated-declarations"
static void tray_icon_activate_cb(GtkStatusIcon* status_icon,
                                  gpointer user_data) {
  toggle_window_visibility(MY_APPLICATION(user_data));
}

static void tray_icon_popup_menu_cb(GtkStatusIcon* status_icon,
                                    guint button,
                                    guint activate_time,
                                    gpointer user_data) {
  MyApplication* self = MY_APPLICATION(user_data);
  GtkWidget* menu = gtk_menu_new();

  const gchar* now_playing =
      (self->tray_now_playing != nullptr && self->tray_now_playing[0] != '\0')
          ? self->tray_now_playing
          : "Not Playing";
  GtkWidget* now_playing_item = gtk_menu_item_new_with_label(now_playing);
  gtk_widget_set_sensitive(now_playing_item, FALSE);
  gtk_menu_shell_append(GTK_MENU_SHELL(menu), now_playing_item);

  gtk_menu_shell_append(GTK_MENU_SHELL(menu), gtk_separator_menu_item_new());

  const gchar* play_label =
      self->tray_has_track ? (self->tray_playing ? "Pause" : "Play")
                           : "Play / Pause";
  GtkWidget* play_pause_item = gtk_menu_item_new_with_label(play_label);
  gtk_widget_set_sensitive(play_pause_item, self->tray_has_track);
  g_signal_connect(play_pause_item, "activate",
                   G_CALLBACK(tray_menu_play_pause_cb), self);
  gtk_menu_shell_append(GTK_MENU_SHELL(menu), play_pause_item);

  GtkWidget* prev_item = gtk_menu_item_new_with_label("Previous Track");
  gtk_widget_set_sensitive(prev_item, self->tray_has_track);
  g_signal_connect(prev_item, "activate", G_CALLBACK(tray_menu_previous_cb),
                   self);
  gtk_menu_shell_append(GTK_MENU_SHELL(menu), prev_item);

  GtkWidget* next_item = gtk_menu_item_new_with_label("Next Track");
  gtk_widget_set_sensitive(next_item, self->tray_has_track);
  g_signal_connect(next_item, "activate", G_CALLBACK(tray_menu_next_cb), self);
  gtk_menu_shell_append(GTK_MENU_SHELL(menu), next_item);

  GtkWidget* fav_item = gtk_menu_item_new_with_label(
      self->tray_is_starred ? "Remove from Favorites" : "Add to Favorites");
  gtk_widget_set_sensitive(fav_item, self->tray_has_track);
  g_signal_connect(fav_item, "activate",
                   G_CALLBACK(tray_menu_toggle_favorite_cb), self);
  gtk_menu_shell_append(GTK_MENU_SHELL(menu), fav_item);

  gtk_menu_shell_append(GTK_MENU_SHELL(menu), gtk_separator_menu_item_new());

  const gboolean visible =
      self->main_window != nullptr &&
      gtk_widget_get_visible(GTK_WIDGET(self->main_window));
  GtkWidget* toggle_item =
      gtk_menu_item_new_with_label(visible ? "Hide Kikite" : "Show Kikite");
  g_signal_connect(toggle_item, "activate", G_CALLBACK(tray_menu_toggle_cb),
                   self);
  gtk_menu_shell_append(GTK_MENU_SHELL(menu), toggle_item);

  gtk_menu_shell_append(GTK_MENU_SHELL(menu), gtk_separator_menu_item_new());

  GtkWidget* quit_item = gtk_menu_item_new_with_label("Quit");
  g_signal_connect(quit_item, "activate", G_CALLBACK(tray_menu_quit_cb), self);
  gtk_menu_shell_append(GTK_MENU_SHELL(menu), quit_item);

  gtk_widget_show_all(menu);
  g_signal_connect(menu, "selection-done", G_CALLBACK(gtk_widget_destroy),
                   nullptr);
  gtk_menu_popup(GTK_MENU(menu), nullptr, nullptr,
                 gtk_status_icon_position_menu, status_icon, button,
                 activate_time);
}

static void ensure_tray_icon(MyApplication* self) {
  if (self->tray_icon != nullptr) {
    gtk_status_icon_set_visible(self->tray_icon, TRUE);
    return;
  }

  GtkStatusIcon* icon = nullptr;
  g_autofree gchar* exe_path = g_file_read_link("/proc/self/exe", nullptr);
  if (exe_path != nullptr) {
    g_autofree gchar* exe_dir = g_path_get_dirname(exe_path);
    g_autofree gchar* icon_path = g_build_filename(
        exe_dir, "data", "flutter_assets", "assets", "icons", "kikite.png",
        nullptr);
    if (g_file_test(icon_path, G_FILE_TEST_EXISTS)) {
      icon = gtk_status_icon_new_from_file(icon_path);
    }
  }
  if (icon == nullptr) {
    GtkIconTheme* theme = gtk_icon_theme_get_default();
    if (theme != nullptr && gtk_icon_theme_has_icon(theme, "kikite")) {
      icon = gtk_status_icon_new_from_icon_name("kikite");
    } else {
      icon = gtk_status_icon_new_from_icon_name("audio-x-generic");
    }
  }

  self->tray_icon = icon;
  gtk_status_icon_set_tooltip_text(icon, "Kikite");
  gtk_status_icon_set_visible(icon, TRUE);
  g_signal_connect(icon, "activate", G_CALLBACK(tray_icon_activate_cb), self);
  g_signal_connect(icon, "popup-menu", G_CALLBACK(tray_icon_popup_menu_cb),
                   self);
}
#pragma GCC diagnostic pop

static gboolean window_delete_event_cb(GtkWidget* widget,
                                       GdkEvent* event,
                                       gpointer user_data) {
  MyApplication* self = MY_APPLICATION(user_data);
  if (self->minimize_to_tray && !self->quitting) {
    gtk_widget_hide(widget);
    emit_visibility_changed(self, FALSE);
    return TRUE;
  }
  return FALSE;
}

static void window_destroy_cb(GtkWidget* widget, gpointer user_data) {
  MyApplication* self = MY_APPLICATION(user_data);
  if (GTK_WIDGET(self->main_window) == widget) {
    g_clear_object(&self->capture_press_gesture);
    g_clear_object(&self->capture_motion_controller);
    self->active_resize_cursor = nullptr;
    self->main_window = nullptr;
    self->view = nullptr;
  }
}

static void window_method_call_cb(FlMethodChannel* channel,
                                  FlMethodCall* method_call,
                                  gpointer user_data) {
  MyApplication* self = MY_APPLICATION(user_data);
  const gchar* method = fl_method_call_get_name(method_call);
  g_autoptr(FlMethodResponse) response = nullptr;

  if (self->main_window == nullptr) {
    response = FL_METHOD_RESPONSE(
        fl_method_success_response_new(fl_value_new_bool(FALSE)));
    fl_method_call_respond(method_call, response, nullptr);
    return;
  }

  if (strcmp(method, "setFullscreen") == 0) {
    FlValue* args = fl_method_call_get_args(method_call);
    gboolean fullscreen = FALSE;
    if (args != nullptr && fl_value_get_type(args) == FL_VALUE_TYPE_BOOL) {
      fullscreen = fl_value_get_bool(args);
    }
    if (fullscreen) {
      gtk_window_fullscreen(self->main_window);
    } else {
      gtk_window_unfullscreen(self->main_window);
    }
    response = FL_METHOD_RESPONSE(
        fl_method_success_response_new(fl_value_new_bool(fullscreen)));
  } else if (strcmp(method, "isFullscreen") == 0) {
    GdkWindow* gdk_win = gtk_widget_get_window(GTK_WIDGET(self->main_window));
    gboolean is_fs = gdk_win != nullptr &&
                     (gdk_window_get_state(gdk_win) &
                      GDK_WINDOW_STATE_FULLSCREEN) != 0;
    response = FL_METHOD_RESPONSE(
        fl_method_success_response_new(fl_value_new_bool(is_fs)));
  } else if (strcmp(method, "setFrameless") == 0) {
    FlValue* args = fl_method_call_get_args(method_call);
    gboolean frameless = FALSE;
    if (args != nullptr && fl_value_get_type(args) == FL_VALUE_TYPE_BOOL) {
      frameless = fl_value_get_bool(args);
    }
    write_frameless_pref(frameless);
    gboolean was_decorated = gtk_window_get_decorated(self->main_window);
    gboolean want_decorated = !frameless;
    gboolean applied = TRUE;
    if (was_decorated != want_decorated) {
      GdkDisplay* display = gdk_display_get_default();
      gboolean is_wayland =
          display != nullptr &&
          g_strcmp0(G_OBJECT_TYPE_NAME(display), "GdkWaylandDisplay") == 0;
      gboolean is_mapped = gtk_widget_get_mapped(GTK_WIDGET(self->main_window));
      if (is_wayland && is_mapped) {
        // On Wayland (e.g. KDE KWin), xdg_toplevel_decoration is negotiated
        // before map. Hiding and re-showing a mapped FlView tears down its
        // EGL surface and produces a black screen, so persist the pref for
        // next launch and report applied = FALSE (restart required).
        self->is_frameless = !was_decorated;
        applied = FALSE;
      } else {
        if (!gtk_widget_get_realized(GTK_WIDGET(self->main_window))) {
          apply_frameless_titlebar(self->main_window, frameless);
        } else {
          gtk_window_set_decorated(self->main_window, want_decorated);
        }
        GdkWindow* gdk_win =
            gtk_widget_get_window(GTK_WIDGET(self->main_window));
        if (gdk_win != nullptr) {
          gdk_window_set_decorations(
              gdk_win, want_decorated ? GDK_DECOR_ALL : (GdkWMDecoration)0);
        }
        gtk_widget_queue_resize(GTK_WIDGET(self->main_window));
        if (self->view != nullptr) {
          gtk_widget_queue_draw(GTK_WIDGET(self->view));
        }
        self->is_frameless = frameless;
      }
    } else {
      self->is_frameless = frameless;
    }
    response = FL_METHOD_RESPONSE(
        fl_method_success_response_new(fl_value_new_bool(applied)));
  } else if (strcmp(method, "setTransparent") == 0) {
    gboolean transparent = FALSE;
    FlValue* args = fl_method_call_get_args(method_call);
    if (args != nullptr && fl_value_get_type(args) == FL_VALUE_TYPE_BOOL) {
      transparent = fl_value_get_bool(args);
    }
    write_transparent_pref(transparent);
    self->is_transparent = transparent;
    if (self->view != nullptr) {
      GdkRGBA bg = {0.0, 0.0, 0.0, transparent ? 0.0 : 1.0};
      fl_view_set_background_color(self->view, &bg);
    }
    gtk_widget_queue_draw(GTK_WIDGET(self->main_window));
    response = FL_METHOD_RESPONSE(
        fl_method_success_response_new(fl_value_new_bool(TRUE)));
  } else if (strcmp(method, "startDrag") == 0) {
    gint button = self->last_button_press_button != 0
                      ? static_cast<gint>(self->last_button_press_button)
                      : 1;
    gint root_x = self->last_button_press_root_x;
    gint root_y = self->last_button_press_root_y;
    guint32 timestamp = self->last_button_press_time;
    if (timestamp == 0) {
      timestamp = gtk_get_current_event_time();
      GdkWindow* gdk_win = gtk_widget_get_window(GTK_WIDGET(self->main_window));
      if (gdk_win != nullptr) {
        GdkDisplay* display = gdk_window_get_display(gdk_win);
        if (display != nullptr) {
          GdkSeat* seat = gdk_display_get_default_seat(display);
          if (seat != nullptr) {
            GdkDevice* pointer = gdk_seat_get_pointer(seat);
            if (pointer != nullptr) {
              gdk_device_get_position(pointer, nullptr, &root_x, &root_y);
            }
          }
        }
      }
    }
    gtk_window_begin_move_drag(self->main_window, button, root_x, root_y,
                               timestamp);
    response = FL_METHOD_RESPONSE(
        fl_method_success_response_new(fl_value_new_bool(TRUE)));
  } else if (strcmp(method, "raise") == 0) {
    gtk_widget_show(GTK_WIDGET(self->main_window));
    gtk_window_present(GTK_WINDOW(self->main_window));
    if (self->view != nullptr) {
      gtk_widget_queue_draw(GTK_WIDGET(self->view));
    }
    emit_visibility_changed(self, TRUE);
    response = FL_METHOD_RESPONSE(
        fl_method_success_response_new(fl_value_new_bool(TRUE)));
  } else if (strcmp(method, "minimize") == 0) {
    gtk_window_iconify(self->main_window);
    response = FL_METHOD_RESPONSE(
        fl_method_success_response_new(fl_value_new_bool(TRUE)));
  } else if (strcmp(method, "toggleMaximize") == 0) {
    GdkWindow* gdk_win = gtk_widget_get_window(GTK_WIDGET(self->main_window));
    gboolean is_max = gdk_win != nullptr &&
                      (gdk_window_get_state(gdk_win) &
                       GDK_WINDOW_STATE_MAXIMIZED) != 0;
    if (is_max) {
      gtk_window_unmaximize(self->main_window);
    } else {
      gtk_window_maximize(self->main_window);
    }
    response = FL_METHOD_RESPONSE(
        fl_method_success_response_new(fl_value_new_bool(!is_max)));
  } else if (strcmp(method, "isMaximized") == 0) {
    GdkWindow* gdk_win = gtk_widget_get_window(GTK_WIDGET(self->main_window));
    gboolean is_max = gdk_win != nullptr &&
                      (gdk_window_get_state(gdk_win) &
                       GDK_WINDOW_STATE_MAXIMIZED) != 0;
    response = FL_METHOD_RESPONSE(
        fl_method_success_response_new(fl_value_new_bool(is_max)));
  } else if (strcmp(method, "close") == 0) {
    gtk_window_close(self->main_window);
    response = FL_METHOD_RESPONSE(
        fl_method_success_response_new(fl_value_new_bool(TRUE)));
  } else if (strcmp(method, "setAlwaysOnTop") == 0) {
    gboolean enabled = FALSE;
    FlValue* args = fl_method_call_get_args(method_call);
    if (args != nullptr && fl_value_get_type(args) == FL_VALUE_TYPE_BOOL) {
      enabled = fl_value_get_bool(args);
    }
    self->is_always_on_top = enabled;
    gtk_window_set_keep_above(self->main_window, enabled);
    response = FL_METHOD_RESPONSE(
        fl_method_success_response_new(fl_value_new_bool(TRUE)));
  } else if (strcmp(method, "setMiniPlayerMode") == 0) {
    gboolean enabled = FALSE;
    FlValue* args = fl_method_call_get_args(method_call);
    if (args != nullptr && fl_value_get_type(args) == FL_VALUE_TYPE_BOOL) {
      enabled = fl_value_get_bool(args);
    }
    if (enabled && !self->is_mini_player) {
      GdkWindow* gdk_win =
          gtk_widget_get_window(GTK_WIDGET(self->main_window));
      self->saved_mini_maximized =
          gdk_win != nullptr &&
          (gdk_window_get_state(gdk_win) & GDK_WINDOW_STATE_MAXIMIZED) != 0;
      if (!self->saved_mini_maximized) {
        gtk_window_get_position(self->main_window, &self->saved_mini_x,
                                &self->saved_mini_y);
        gtk_window_get_size(self->main_window, &self->saved_mini_width,
                            &self->saved_mini_height);
      } else {
        self->saved_mini_x = 0;
        self->saved_mini_y = 0;
        self->saved_mini_width = 1280;
        self->saved_mini_height = 720;
        gtk_window_unmaximize(self->main_window);
      }
      self->has_saved_mini_bounds = TRUE;
      self->saved_mini_always_on_top = self->is_always_on_top;
      self->is_always_on_top = TRUE;
      self->is_mini_player = TRUE;
      gtk_window_set_keep_above(self->main_window, TRUE);
      gtk_window_resize(self->main_window, 340, 480);
    } else if (!enabled && self->is_mini_player) {
      self->is_mini_player = FALSE;
      self->is_always_on_top = self->saved_mini_always_on_top;
      gtk_window_set_keep_above(self->main_window, self->is_always_on_top);
      if (self->has_saved_mini_bounds) {
        if (self->saved_mini_width > 0 && self->saved_mini_height > 0) {
          gtk_window_resize(self->main_window, self->saved_mini_width,
                            self->saved_mini_height);
        }
        if (!self->saved_mini_maximized) {
          gtk_window_move(self->main_window, self->saved_mini_x,
                          self->saved_mini_y);
        } else {
          gtk_window_maximize(self->main_window);
        }
        self->has_saved_mini_bounds = FALSE;
      }
    }
    response = FL_METHOD_RESPONSE(
        fl_method_success_response_new(fl_value_new_bool(TRUE)));
  } else if (strcmp(method, "setMinimizeToTray") == 0) {
    gboolean enabled = FALSE;
    FlValue* args = fl_method_call_get_args(method_call);
    if (args != nullptr && fl_value_get_type(args) == FL_VALUE_TYPE_BOOL) {
      enabled = fl_value_get_bool(args);
    }
    self->minimize_to_tray = enabled;
    if (enabled) {
      if (!self->suppress_native_tray_icon) {
        ensure_tray_icon(self);
      }
    } else {
      destroy_tray_icon(self);
      if (!gtk_widget_get_visible(GTK_WIDGET(self->main_window))) {
        gtk_widget_show(GTK_WIDGET(self->main_window));
        gtk_window_present(self->main_window);
        emit_visibility_changed(self, TRUE);
      }
    }
    response = FL_METHOD_RESPONSE(
        fl_method_success_response_new(fl_value_new_bool(TRUE)));
  } else if (strcmp(method, "setNativeTrayIconSuppressed") == 0) {
    gboolean suppressed = FALSE;
    FlValue* args = fl_method_call_get_args(method_call);
    if (args != nullptr && fl_value_get_type(args) == FL_VALUE_TYPE_BOOL) {
      suppressed = fl_value_get_bool(args);
    }
    self->suppress_native_tray_icon = suppressed;
    if (suppressed) {
      destroy_tray_icon(self);
    } else if (self->minimize_to_tray) {
      ensure_tray_icon(self);
    }
    response = FL_METHOD_RESPONSE(
        fl_method_success_response_new(fl_value_new_bool(TRUE)));
  } else if (strcmp(method, "toggleVisibility") == 0) {
    gboolean visible = toggle_window_visibility(self);
    response = FL_METHOD_RESPONSE(
        fl_method_success_response_new(fl_value_new_bool(visible)));
  } else if (strcmp(method, "isVisible") == 0) {
    gboolean visible = gtk_widget_get_visible(GTK_WIDGET(self->main_window));
    response = FL_METHOD_RESPONSE(
        fl_method_success_response_new(fl_value_new_bool(visible)));
  } else if (strcmp(method, "updateTrayState") == 0) {
    FlValue* args = fl_method_call_get_args(method_call);
    if (args != nullptr && fl_value_get_type(args) == FL_VALUE_TYPE_MAP) {
      FlValue* np_val = fl_value_lookup_string(args, "nowPlaying");
      if (np_val != nullptr &&
          fl_value_get_type(np_val) == FL_VALUE_TYPE_STRING) {
        g_clear_pointer(&self->tray_now_playing, g_free);
        self->tray_now_playing = g_strdup(fl_value_get_string(np_val));
      }
      FlValue* has_val = fl_value_lookup_string(args, "hasTrack");
      if (has_val != nullptr &&
          fl_value_get_type(has_val) == FL_VALUE_TYPE_BOOL) {
        self->tray_has_track = fl_value_get_bool(has_val);
      }
      FlValue* playing_val = fl_value_lookup_string(args, "playing");
      if (playing_val != nullptr &&
          fl_value_get_type(playing_val) == FL_VALUE_TYPE_BOOL) {
        self->tray_playing = fl_value_get_bool(playing_val);
      }
      FlValue* starred_val = fl_value_lookup_string(args, "isStarred");
      if (starred_val != nullptr &&
          fl_value_get_type(starred_val) == FL_VALUE_TYPE_BOOL) {
        self->tray_is_starred = fl_value_get_bool(starred_val);
      }
#pragma GCC diagnostic push
#pragma GCC diagnostic ignored "-Wdeprecated-declarations"
      if (self->tray_icon != nullptr) {
        const gchar* tip =
            (self->tray_has_track && self->tray_now_playing != nullptr &&
             self->tray_now_playing[0] != '\0')
                ? self->tray_now_playing
                : "Kikite";
        gtk_status_icon_set_tooltip_text(self->tray_icon, tip);
      }
#pragma GCC diagnostic pop
    }
    response = FL_METHOD_RESPONSE(
        fl_method_success_response_new(fl_value_new_bool(TRUE)));
  } else {
    response = FL_METHOD_RESPONSE(fl_method_not_implemented_response_new());
  }

  fl_method_call_respond(method_call, response, nullptr);
}

// Clears the GTK window backing surface so FlView's alpha channel composites
// cleanly with Wayland/X11 compositors when transparency is enabled.
static gboolean window_draw_cb(GtkWidget* widget,
                               cairo_t* cr,
                               gpointer user_data) {
  MyApplication* self = MY_APPLICATION(user_data);
  cairo_save(cr);
  cairo_set_operator(cr, CAIRO_OPERATOR_SOURCE);
  if (self->is_transparent) {
    cairo_set_source_rgba(cr, 0.0, 0.0, 0.0, 0.0);
  } else {
    cairo_set_source_rgb(cr, 0.0, 0.0, 0.0);
  }
  cairo_paint(cr);
  cairo_restore(cr);
  return FALSE;
}

// Called when first Flutter frame received.
static void first_frame_cb(MyApplication* self, FlView* view) {
  gtk_widget_show(gtk_widget_get_toplevel(GTK_WIDGET(view)));
}

// Implements GApplication::activate.
static void my_application_activate(GApplication* application) {
  MyApplication* self = MY_APPLICATION(application);

  if (self->main_window != nullptr) {
    gtk_widget_show(GTK_WIDGET(self->main_window));
    gtk_window_present(self->main_window);
    if (self->view != nullptr) {
      gtk_widget_queue_draw(GTK_WIDGET(self->view));
    }
    emit_visibility_changed(self, TRUE);
    return;
  }

  GtkWindow* window =
      GTK_WINDOW(gtk_application_window_new(GTK_APPLICATION(application)));
  self->main_window = window;
  GdkScreen* screen = gtk_widget_get_screen(GTK_WIDGET(window));
  if (screen != nullptr) {
    GdkVisual* visual = gdk_screen_get_rgba_visual(screen);
    if (visual != nullptr) {
      gtk_widget_set_visual(GTK_WIDGET(window), visual);
    }
  }
  gtk_widget_set_app_paintable(GTK_WIDGET(window), TRUE);
  g_signal_connect(window, "draw", G_CALLBACK(window_draw_cb), self);
  g_signal_connect(window, "delete-event",
                   G_CALLBACK(window_delete_event_cb), self);
  g_signal_connect(window, "destroy", G_CALLBACK(window_destroy_cb), self);
  g_signal_connect(window, "window-state-event",
                   G_CALLBACK(window_state_event_cb), self);
  gtk_window_set_default_size(window, 1280, 720);

  // If you want to use a header bar, uncomment the following lines.
  // Header bars are commonly used in GNOME based desktop environments and
  // allow additional widgets to be added to the title bar.
  // See https://docs.gtk.org/gtk3/class.HeaderBar.html
  // GtkHeaderBar* header_bar = GTK_HEADER_BAR(gtk_header_bar_new());
  // gtk_widget_show(GTK_WIDGET(header_bar));
  // gtk_header_bar_set_show_close_button(header_bar, TRUE);
  // gtk_window_set_titlebar(window, GTK_WIDGET(header_bar));

  gtk_window_set_title(window, "kikite");
  self->is_frameless = read_frameless_pref();
  if (self->is_frameless) {
    apply_frameless_titlebar(window, TRUE);
  }

  g_autoptr(FlDartProject) project = fl_dart_project_new();
  fl_dart_project_set_dart_entrypoint_arguments(
      project, self->dart_entrypoint_arguments);
  const gchar* disable_impeller = g_getenv("KIKITE_DISABLE_IMPELLER");
  if (disable_impeller == nullptr || disable_impeller[0] != '1') {
    fl_dart_project_set_enable_impeller(project, TRUE);
  }

  FlView* view = fl_view_new(project);
  self->view = view;
  self->is_transparent = read_transparent_pref();
  GdkRGBA background_color = {0.0, 0.0, 0.0, self->is_transparent ? 0.0 : 1.0};
  fl_view_set_background_color(view, &background_color);
  gtk_widget_show(GTK_WIDGET(view));
  gtk_container_add(GTK_CONTAINER(window), GTK_WIDGET(view));

  // Show the window when Flutter renders.
  // Requires the view to be realized so we can start rendering.
  self->capture_press_gesture = gtk_gesture_multi_press_new(GTK_WIDGET(window));
  gtk_gesture_single_set_button(
      GTK_GESTURE_SINGLE(self->capture_press_gesture), 0);
  gtk_event_controller_set_propagation_phase(
      GTK_EVENT_CONTROLLER(self->capture_press_gesture), GTK_PHASE_CAPTURE);
  g_signal_connect(self->capture_press_gesture, "pressed",
                   G_CALLBACK(window_capture_press_cb), self);
  self->capture_motion_controller =
      gtk_event_controller_motion_new(GTK_WIDGET(window));
  gtk_event_controller_set_propagation_phase(self->capture_motion_controller,
                                             GTK_PHASE_CAPTURE);
  g_signal_connect(self->capture_motion_controller, "motion",
                   G_CALLBACK(window_capture_motion_cb), self);
  g_signal_connect(self->capture_motion_controller, "leave",
                   G_CALLBACK(window_capture_leave_cb), self);
  g_signal_connect_swapped(view, "first-frame", G_CALLBACK(first_frame_cb),
                           self);
  gtk_widget_realize(GTK_WIDGET(view));

  fl_register_plugins(FL_PLUGIN_REGISTRY(view));

  g_autoptr(FlStandardMethodCodec) codec = fl_standard_method_codec_new();
  self->window_channel = fl_method_channel_new(
      fl_engine_get_binary_messenger(fl_view_get_engine(view)),
      "kikite/window",
      FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(
      self->window_channel, window_method_call_cb, self, nullptr);

  self->deeplink_channel = fl_method_channel_new(
      fl_engine_get_binary_messenger(fl_view_get_engine(view)),
      "kikite/deeplink",
      FL_METHOD_CODEC(codec));

  gtk_widget_grab_focus(GTK_WIDGET(view));
}

// Handles both cold-start and second-instance invocations (e.g. xdg-open kikite://...).
static gint my_application_command_line(GApplication* application,
                                        GApplicationCommandLine* command_line) {
  MyApplication* self = MY_APPLICATION(application);
  gint argc = 0;
  gchar** argv = g_application_command_line_get_arguments(command_line, &argc);

  if (self->main_window == nullptr) {
    if (argc > 1) {
      g_clear_pointer(&self->dart_entrypoint_arguments, g_strfreev);
      self->dart_entrypoint_arguments = g_strdupv(argv + 1);
    }
    g_application_activate(application);
  } else {
    if (self->main_window != nullptr) {
      gtk_widget_show(GTK_WIDGET(self->main_window));
      gtk_window_present(self->main_window);
    }
    if (self->deeplink_channel != nullptr && argc > 1) {
      for (gint i = 1; i < argc; ++i) {
        if (argv[i] != nullptr && argv[i][0] != '\0') {
          g_autoptr(FlValue) arg_val = fl_value_new_string(argv[i]);
          fl_method_channel_invoke_method(self->deeplink_channel, "onLink",
                                          arg_val, nullptr, nullptr, nullptr);
        }
      }
    }
  }

  g_strfreev(argv);
  return 0;
}

// Implements GApplication::local_command_line.
static gboolean my_application_local_command_line(GApplication* application,
                                                  gchar*** arguments,
                                                  int* exit_status) {
  MyApplication* self = MY_APPLICATION(application);
  // Let GApplication route command-line invocations to the primary instance
  // when already running (for single-instance kikite:// deep links).
  if (*arguments != nullptr && (*arguments)[0] != nullptr) {
    self->dart_entrypoint_arguments = g_strdupv(*arguments + 1);
  }
  return G_APPLICATION_CLASS(my_application_parent_class)
      ->local_command_line(application, arguments, exit_status);
}

// Implements GApplication::startup.
static void my_application_startup(GApplication* application) {
  // MyApplication* self = MY_APPLICATION(object);

  // Perform any actions required at application startup.

  G_APPLICATION_CLASS(my_application_parent_class)->startup(application);
}

// Implements GApplication::shutdown.
static void my_application_shutdown(GApplication* application) {
  // MyApplication* self = MY_APPLICATION(object);

  // Perform any actions required at application shutdown.

  G_APPLICATION_CLASS(my_application_parent_class)->shutdown(application);
}

// Implements GObject::dispose.
static void my_application_dispose(GObject* object) {
  MyApplication* self = MY_APPLICATION(object);
  destroy_tray_icon(self);
  g_clear_pointer(&self->tray_now_playing, g_free);
  g_clear_object(&self->capture_press_gesture);
  g_clear_object(&self->capture_motion_controller);
  self->active_resize_cursor = nullptr;
  g_clear_object(&self->window_channel);
  g_clear_object(&self->deeplink_channel);
  self->main_window = nullptr;
  self->view = nullptr;
  g_clear_pointer(&self->dart_entrypoint_arguments, g_strfreev);
  G_OBJECT_CLASS(my_application_parent_class)->dispose(object);
}

static void my_application_class_init(MyApplicationClass* klass) {
  G_APPLICATION_CLASS(klass)->activate = my_application_activate;
  G_APPLICATION_CLASS(klass)->command_line = my_application_command_line;
  G_APPLICATION_CLASS(klass)->local_command_line =
      my_application_local_command_line;
  G_APPLICATION_CLASS(klass)->startup = my_application_startup;
  G_APPLICATION_CLASS(klass)->shutdown = my_application_shutdown;
  G_OBJECT_CLASS(klass)->dispose = my_application_dispose;
}

static void my_application_init(MyApplication* self) {}

MyApplication* my_application_new() {
  // Set the program name to the application ID, which helps various systems
  // like GTK and desktop environments map this running application to its
  // corresponding .desktop file. This ensures better integration by allowing
  // the application to be recognized beyond its binary name.
  g_set_prgname(APPLICATION_ID);

  return MY_APPLICATION(
      g_object_new(my_application_get_type(), "application-id", APPLICATION_ID,
                   "flags", G_APPLICATION_HANDLES_COMMAND_LINE, nullptr));
}
