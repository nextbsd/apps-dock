/*
 * Copyright (C) 2026 Joseph Maloney <pkgdemonteam@gmail.com>
 * SPDX-License-Identifier: GPL-3.0-or-later
 */
#include <mach/mach.h>
#include <servers/bootstrap.h>

#include <string.h>

#include "settingshelper_types.h"
#include "settingshelperUser.h"		/* MIG user stubs, made by the build */
#include "DockSoundHelper.h"

int
DockSoundSetDevice(const char *key, int output)
{
  mach_port_t port = MACH_PORT_NULL;
  SHAuthForm form;
  SHSoundDevice device;
  int status = -1;
  kern_return_t kr;

  if (key == NULL || strlen(key) > SH_SOUND_DEVICE_MAX)
    return SH_ERR_INVALID;
  if (bootstrap_look_up(bootstrap_port, SH_SERVICE_NAME, &port) != KERN_SUCCESS)
    return -1;
  /* The form is all zeroes for now (settingshelper.defs): the helper
     checks the caller's session, not a form. */
  memset(form, 0, sizeof(form));
  memset(device, 0, sizeof(device));
  strlcpy(device, key, sizeof(device));
  kr = output ? sh_set_sound_output(port, form, device, &status)
    : sh_set_sound_input(port, form, device, &status);
  if (kr != KERN_SUCCESS)
    status = -1;
  (void)mach_port_deallocate(mach_task_self(), port);
  return status;
}
