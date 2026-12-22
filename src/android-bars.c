#include <gdk/android/gdkandroid.h>

/* GTK paints the area behind the system bars in a fixed gray and has no API to
 * change it, so call the method of its activity that sets the color. */
void
mando_set_bars_color (GdkSurface *surface, const GdkRGBA *color)
{
  JNIEnv *env = gdk_android_display_get_env (gdk_surface_get_display (surface));
  jobject activity = gdk_android_toplevel_get_activity (GDK_ANDROID_TOPLEVEL (surface));
  jclass klass;
  jmethodID method;
  guint32 argb = 0xff000000u
               | (guint32) (color->red * 255 + 0.5) << 16
               | (guint32) (color->green * 255 + 0.5) << 8
               | (guint32) (color->blue * 255 + 0.5);

  if (activity == NULL)
    return;

  klass = (*env)->GetObjectClass (env, activity);
  method = (*env)->GetMethodID (env, klass, "postWindowConfiguration", "(IZ)V");
  if (method != NULL)
    (*env)->CallVoidMethod (env, activity, method, (jint) argb, JNI_FALSE);
  else
    (*env)->ExceptionClear (env);

  (*env)->DeleteLocalRef (env, klass);
  (*env)->DeleteLocalRef (env, activity);
}
