/*
 * Copyright (C) 2026 Joseph Maloney <pkgdemonteam@gmail.com>
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * Choosing the output from the Dock (nextbsd/nextbsd#783): with audiod,
 * the system mixer, the output is audiod's Output preference, which only
 * SettingsHelper writes. Its SetSoundOutput needs no password from the
 * console user (org.nextbsd.settings.sound, is-session-owner), so the
 * extra calls it directly, as Sound.app does through NBSettings, from
 * plain C: the MIG stubs need Mach's headers, not GNUstep's.
 */
#ifndef DOCK_SOUND_HELPER_H
#define DOCK_SOUND_HELPER_H

/* Make `key` (an SNAudioDevice's key) the output (output != 0) or the
   input. 0 when done; a SettingsHelper status (SH_ERR_*), or -1 when the
   helper can't be reached. */
int DockSoundSetDevice(const char *key, int output);

#endif
