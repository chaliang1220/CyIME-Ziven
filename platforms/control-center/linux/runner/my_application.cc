#include "my_application.h"

#include <flutter_linux/flutter_linux.h>

#include "flutter/generated_plugin_registrant.h"

#ifdef ZIME_HAVE_X11
#include <gdk/gdkx.h>
#include <X11/Xlib.h>
#include <X11/keysym.h>
#endif

#pragma GCC diagnostic ignored "-Wdeprecated-declarations"

struct _MyApplication {
  GtkApplication parent_instance;
  char** dart_entrypoint_arguments;
  GtkWindow* window;
  GtkStatusIcon* status_icon;
  FlMethodChannel* desktop_channel;
  gint quitting;
  gboolean hotkey_available;
};

G_DEFINE_TYPE(MyApplication, my_application, GTK_TYPE_APPLICATION)

static void show_main_window(MyApplication* self) {
  if (self->window == nullptr) return;
  gtk_widget_show(GTK_WIDGET(self->window));
  gtk_window_deiconify(self->window);
  gtk_window_present(self->window);
}

static void quit_application(MyApplication* self) {
  g_atomic_int_set(&self->quitting, TRUE);
  if (self->window != nullptr) {
    gtk_widget_hide(GTK_WIDGET(self->window));
  }
  g_application_quit(G_APPLICATION(self));
}

static gboolean window_delete_cb(GtkWidget* widget,
                                 GdkEvent* event,
                                 gpointer user_data) {
  MyApplication* self = MY_APPLICATION(user_data);
  if (g_atomic_int_get(&self->quitting)) return FALSE;
  gtk_widget_hide(widget);
  return TRUE;
}

static void tray_activate_cb(GtkStatusIcon* icon, gpointer user_data) {
  show_main_window(MY_APPLICATION(user_data));
}

static void tray_popup_menu_cb(GtkStatusIcon* icon,
                               guint button,
                               guint32 activate_time,
                               gpointer user_data) {
  MyApplication* self = MY_APPLICATION(user_data);
  GtkWidget* menu = gtk_menu_new();
  GtkWidget* show_item = gtk_menu_item_new_with_label("打开 ZIME Hub");
  GtkWidget* hide_item = gtk_menu_item_new_with_label("隐藏窗口");
  GtkWidget* quit_item = gtk_menu_item_new_with_label("退出 ZIME Hub");
  g_signal_connect_swapped(show_item, "activate",
                           G_CALLBACK(show_main_window), self);
  g_signal_connect_swapped(hide_item, "activate",
                           G_CALLBACK(gtk_widget_hide), self->window);
  g_signal_connect_swapped(quit_item, "activate",
                           G_CALLBACK(quit_application), self);
  gtk_menu_shell_append(GTK_MENU_SHELL(menu), show_item);
  gtk_menu_shell_append(GTK_MENU_SHELL(menu), hide_item);
  gtk_menu_shell_append(GTK_MENU_SHELL(menu),
                        gtk_separator_menu_item_new());
  gtk_menu_shell_append(GTK_MENU_SHELL(menu), quit_item);
  gtk_widget_show_all(menu);
  g_signal_connect(menu, "deactivate", G_CALLBACK(gtk_widget_destroy), menu);
  gtk_menu_popup_at_pointer(GTK_MENU(menu), nullptr);
}

static void desktop_method_call_cb(FlMethodChannel* channel,
                                   FlMethodCall* method_call,
                                   gpointer user_data) {
  MyApplication* self = MY_APPLICATION(user_data);
  const gchar* method = fl_method_call_get_name(method_call);
  if (g_strcmp0(method, "showWindow") == 0) {
    show_main_window(self);
    fl_method_call_respond_success(method_call, nullptr, nullptr);
  } else if (g_strcmp0(method, "hideWindow") == 0) {
    if (self->window != nullptr) {
      gtk_widget_hide(GTK_WIDGET(self->window));
    }
    fl_method_call_respond_success(method_call, nullptr, nullptr);
  } else if (g_strcmp0(method, "quit") == 0) {
    quit_application(self);
    fl_method_call_respond_success(method_call, nullptr, nullptr);
  } else if (g_strcmp0(method, "getCapabilities") == 0) {
    g_autoptr(FlValue) caps = fl_value_new_map();
    fl_value_set_string_take(caps, "tray",
                             fl_value_new_bool(self->status_icon != nullptr));
    fl_value_set_string_take(caps, "hotkey",
                             fl_value_new_bool(self->hotkey_available));
    fl_method_call_respond_success(method_call, caps, nullptr);
  } else {
    fl_method_call_respond_not_implemented(method_call, nullptr);
  }
}

#ifdef ZIME_HAVE_X11
static int ignore_x_error(Display* display, XErrorEvent* event) {
  return 0;
}

static gboolean hotkey_show_cb(gpointer user_data) {
  MyApplication* self = MY_APPLICATION(user_data);
  if (!g_atomic_int_get(&self->quitting)) {
    show_main_window(self);
  }
  return G_SOURCE_REMOVE;
}

static gpointer hotkey_thread(gpointer user_data) {
  MyApplication* self = MY_APPLICATION(user_data);
  Display* display = XOpenDisplay(nullptr);
  if (display == nullptr) return nullptr;
  Window root = DefaultRootWindow(display);
  KeyCode keycode = XKeysymToKeycode(display, XK_Z);
  if (keycode == 0) {
    XCloseDisplay(display);
    return nullptr;
  }
  XErrorHandler previous = XSetErrorHandler(ignore_x_error);
  const unsigned int mods = ControlMask | Mod1Mask | ShiftMask;
  const unsigned int extra[] = {0, Mod2Mask, LockMask, LockMask | Mod2Mask};
  for (unsigned int mask : extra) {
    XGrabKey(display, keycode, mods | mask, root, False, GrabModeAsync,
             GrabModeAsync);
  }
  XSync(display, False);
  XSetErrorHandler(previous);
  while (!g_atomic_int_get(&self->quitting)) {
    XEvent event;
    XNextEvent(display, &event);
    if (event.type == KeyPress && event.xkey.keycode == keycode) {
      g_main_context_invoke(nullptr, hotkey_show_cb, self);
    }
  }
  XCloseDisplay(display);
  return nullptr;
}
#endif

// Called when first Flutter frame received.
static void first_frame_cb(MyApplication* self, FlView* view) {
  if (!g_atomic_int_get(&self->quitting)) {
    gtk_widget_show(gtk_widget_get_toplevel(GTK_WIDGET(view)));
  }
}

// Implements GApplication::activate.
static void my_application_activate(GApplication* application) {
  MyApplication* self = MY_APPLICATION(application);
  if (self->window != nullptr) {
    show_main_window(self);
    return;
  }

  GtkWindow* window =
      GTK_WINDOW(gtk_application_window_new(GTK_APPLICATION(application)));
  self->window = window;
  g_signal_connect(window, "delete-event", G_CALLBACK(window_delete_cb),
                   self);
  gtk_window_set_default_size(window, 1280, 720);
  gtk_window_set_title(window, "ZIME Hub");

  g_autoptr(FlDartProject) project = fl_dart_project_new();
  fl_dart_project_set_dart_entrypoint_arguments(
      project, self->dart_entrypoint_arguments);

  FlView* view = fl_view_new(project);
  GdkRGBA background_color;
  // Background defaults to black, override it here if necessary, e.g. #00000000
  // for transparent.
  gdk_rgba_parse(&background_color, "#000000");
  fl_view_set_background_color(view, &background_color);
  gtk_widget_show(GTK_WIDGET(view));
  gtk_container_add(GTK_CONTAINER(window), GTK_WIDGET(view));

  // Show the window when Flutter renders.
  // Requires the view to be realized so we can start rendering.
  g_signal_connect_swapped(view, "first-frame", G_CALLBACK(first_frame_cb),
                           self);
  gtk_widget_realize(GTK_WIDGET(view));

  fl_register_plugins(FL_PLUGIN_REGISTRY(view));

  g_autoptr(FlMethodCodec) codec =
      FL_METHOD_CODEC(fl_standard_method_codec_new());
  self->desktop_channel = fl_method_channel_new(
      fl_engine_get_binary_messenger(fl_view_get_engine(view)),
      "com.ziven.zime/desktop_shell", codec);
  fl_method_channel_set_method_call_handler(
      self->desktop_channel, desktop_method_call_cb, self, nullptr);

  self->status_icon = gtk_status_icon_new_from_icon_name("input-keyboard");
  gtk_status_icon_set_tooltip_text(self->status_icon, "ZIME Hub");
  g_signal_connect(self->status_icon, "activate", G_CALLBACK(tray_activate_cb),
                   self);
  g_signal_connect(self->status_icon, "popup-menu",
                   G_CALLBACK(tray_popup_menu_cb), self);

#ifdef ZIME_HAVE_X11
  GdkDisplay* display = gdk_display_get_default();
  if (display != nullptr && GDK_IS_X11_DISPLAY(display)) {
    self->hotkey_available = TRUE;
    g_thread_new("zime-hotkey", hotkey_thread, self);
  }
#endif

  gtk_widget_grab_focus(GTK_WIDGET(view));
}

// Implements GApplication::local_command_line.
static gboolean my_application_local_command_line(GApplication* application,
                                                  gchar*** arguments,
                                                  int* exit_status) {
  MyApplication* self = MY_APPLICATION(application);
  // Strip out the first argument as it is the binary name.
  self->dart_entrypoint_arguments = g_strdupv(*arguments + 1);

  g_autoptr(GError) error = nullptr;
  if (!g_application_register(application, nullptr, &error)) {
    g_warning("Failed to register: %s", error->message);
    *exit_status = 1;
    return TRUE;
  }
  g_application_activate(application);
  *exit_status = 0;

  return TRUE;
}

// Implements GApplication::startup.
static void my_application_startup(GApplication* application) {
  G_APPLICATION_CLASS(my_application_parent_class)->startup(application);
}

// Implements GApplication::shutdown.
static void my_application_shutdown(GApplication* application) {
  MyApplication* self = MY_APPLICATION(application);
  g_atomic_int_set(&self->quitting, TRUE);
  G_APPLICATION_CLASS(my_application_parent_class)->shutdown(application);
}

// Implements GObject::dispose.
static void my_application_dispose(GObject* object) {
  MyApplication* self = MY_APPLICATION(object);
  g_atomic_int_set(&self->quitting, TRUE);
  if (self->status_icon != nullptr) {
    gtk_status_icon_set_visible(self->status_icon, FALSE);
    g_clear_object(&self->status_icon);
  }
  g_clear_object(&self->desktop_channel);
  self->window = nullptr;
  g_clear_pointer(&self->dart_entrypoint_arguments, g_strfreev);
  G_OBJECT_CLASS(my_application_parent_class)->dispose(object);
}

static void my_application_class_init(MyApplicationClass* klass) {
  G_APPLICATION_CLASS(klass)->activate = my_application_activate;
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

  return MY_APPLICATION(g_object_new(my_application_get_type(),
                                     "application-id", APPLICATION_ID, "flags",
                                     G_APPLICATION_NON_UNIQUE, nullptr));
}
