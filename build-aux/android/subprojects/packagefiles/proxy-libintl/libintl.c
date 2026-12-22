/*
 * Android has no gettext, and proxy-libintl only returns the original text
 * there. This replacement reads the .mo files that ship in the APK.
 *
 * Copyright (C) 2026 Cleo Menezes Jr.
 * SPDX-License-Identifier: GPL-3.0-or-later
 */

#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/system_properties.h>

#include "libintl.h"

#ifndef FILES_DIR
#define FILES_DIR "/data/data/%s/files"
#endif

#define MO_MAGIC 0x950412deu

typedef struct Catalog {
  char *domain;
  char *dir;
  char *data;
  uint32_t size;
  int loaded;
  struct Catalog *next;
} Catalog;

static pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER;
static Catalog *catalogs = NULL;
static char *current_domain = NULL;

static Catalog *
get_catalog (const char *domain)
{
  Catalog *c;

  for (c = catalogs; c != NULL; c = c->next)
    if (strcmp (c->domain, domain) == 0)
      return c;

  c = calloc (1, sizeof (Catalog));
  c->domain = strdup (domain);
  c->dir = strdup ("/share/locale");
  c->next = catalogs;
  catalogs = c;
  return c;
}

static void
get_files_dir (char *dir, size_t size)
{
  char package[256] = "";
  FILE *f = fopen ("/proc/self/cmdline", "r");

  if (f != NULL)
    {
      size_t n = fread (package, 1, sizeof (package) - 1, f);
      package[n] = '\0';
      fclose (f);
    }
  snprintf (dir, size, FILES_DIR, package);
}

static uint32_t
word (const Catalog *c, uint32_t offset)
{
  uint32_t value = 0;

  if (offset <= c->size - 4)
    memcpy (&value, c->data + offset, 4);
  return value;
}

static int
load_file (Catalog *c, const char *path)
{
  FILE *f = fopen (path, "rb");
  long size;

  if (f == NULL)
    return 0;

  fseek (f, 0, SEEK_END);
  size = ftell (f);
  rewind (f);
  if (size >= 28 && (c->data = malloc (size + 1)) != NULL)
    {
      c->size = size;
      c->data[size] = '\0';
      if (fread (c->data, 1, size, f) != (size_t) size || word (c, 0) != MO_MAGIC)
        {
          free (c->data);
          c->data = NULL;
        }
    }
  fclose (f);
  return c->data != NULL;
}

static void
load (Catalog *c)
{
  char locale[PROP_VALUE_MAX] = "";
  char files[320], path[1024];
  char *region;
  size_t language;

  c->loaded = 1;
  /* The first is only set once the user picks a language. */
  if (__system_property_get ("persist.sys.locale", locale) <= 0)
    __system_property_get ("ro.product.locale", locale);
  if (locale[0] == '\0')
    return;

  get_files_dir (files, sizeof (files));
  language = strcspn (locale, "-_");
  region = strrchr (locale, '-');
  if (region != NULL)
    {
      snprintf (path, sizeof (path), "%s%s/%.*s_%s/LC_MESSAGES/%s.mo",
                files, c->dir, (int) language, locale, region + 1, c->domain);
      if (load_file (c, path))
        return;
    }
  snprintf (path, sizeof (path), "%s%s/%.*s/LC_MESSAGES/%s.mo",
            files, c->dir, (int) language, locale, c->domain);
  load_file (c, path);
}

/* Returns the plural form `index`, or NULL if there is no translation. */
static char *
lookup (const char *domain, const char *msgid, int index)
{
  char *result = NULL;
  Catalog *c;

  pthread_mutex_lock (&lock);
  if (domain == NULL)
    domain = current_domain != NULL ? current_domain : "messages";
  c = get_catalog (domain);
  if (!c->loaded)
    load (c);

  if (c->data != NULL)
    {
      uint32_t low = 0, high = word (c, 8);
      uint32_t originals = word (c, 12), translations = word (c, 16);

      while (low < high)
        {
          uint32_t middle = low + (high - low) / 2;
          uint32_t original = word (c, originals + middle * 8 + 4);
          int order = original < c->size ? strcmp (msgid, c->data + original) : -1;

          if (order == 0)
            {
              uint32_t length = word (c, translations + middle * 8);
              uint32_t start = word (c, translations + middle * 8 + 4);

              if (start < c->size && length <= c->size - start)
                {
                  char *end = c->data + start + length;
                  result = c->data + start;
                  while (index-- > 0 && result + strlen (result) + 1 < end)
                    result += strlen (result) + 1;
                }
              break;
            }
          if (order < 0)
            high = middle;
          else
            low = middle + 1;
        }
    }
  pthread_mutex_unlock (&lock);
  return result;
}

char *
g_libintl_dgettext (const char *domain, const char *msgid)
{
  char *translated = lookup (domain, msgid, 0);
  return translated != NULL ? translated : (char *) msgid;
}

char *
g_libintl_gettext (const char *msgid)
{
  return g_libintl_dgettext (NULL, msgid);
}

char *
g_libintl_dcgettext (const char *domain, const char *msgid, int category)
{
  return g_libintl_dgettext (domain, msgid);
}

/* shortcut: only one/other plurals, read Plural-Forms when adding a language with more. */
char *
g_libintl_dngettext (const char *domain, const char *msgid1, const char *msgid2, unsigned long n)
{
  char *translated = lookup (domain, msgid1, n != 1);
  return translated != NULL ? translated : (char *) (n == 1 ? msgid1 : msgid2);
}

char *
g_libintl_ngettext (const char *msgid1, const char *msgid2, unsigned long n)
{
  return g_libintl_dngettext (NULL, msgid1, msgid2, n);
}

char *
g_libintl_dcngettext (const char *domain, const char *msgid1, const char *msgid2, unsigned long n, int category)
{
  return g_libintl_dngettext (domain, msgid1, msgid2, n);
}

char *
g_libintl_textdomain (const char *domain)
{
  char *result;

  pthread_mutex_lock (&lock);
  if (domain != NULL || current_domain == NULL)
    {
      free (current_domain);
      current_domain = strdup (domain != NULL ? domain : "messages");
    }
  result = current_domain;
  pthread_mutex_unlock (&lock);
  return result;
}

char *
g_libintl_bindtextdomain (const char *domain, const char *dir)
{
  char *result;
  Catalog *c;

  pthread_mutex_lock (&lock);
  c = get_catalog (domain);
  if (dir != NULL && !c->loaded)
    {
      free (c->dir);
      c->dir = strdup (dir);
    }
  result = c->dir;
  pthread_mutex_unlock (&lock);
  return result;
}

char *
g_libintl_bind_textdomain_codeset (const char *domain, const char *codeset)
{
  return (char *) "UTF-8";
}
