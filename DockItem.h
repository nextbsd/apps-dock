/*
 * Dock
 *
 * Copyright (C) 2026 Gregory Casamento <greg.casamento@gmail.com>
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program.  If not, see <https://www.gnu.org/licenses/>.
 */

#import <AppKit/AppKit.h>

typedef enum
  {
    DockItemApplication,
    DockItemX11Window,
    /* A window minimized into the Dock (NextBSD's WindowServer); its
     * xWindow is the WindowServer window id, its icon a live preview. */
    DockItemMinimizedWindow,
    /* A folder whose apps a click lists in a menu: the Preferences tile
     * (nextbsd/nextbsd#852), /System/Applications/Preferences. */
    DockItemFolder
  } DockItemKind;

typedef enum
  {
    DockItemNotRunning,
    DockItemRunning,
    DockItemHidden
  } DockItemState;

@interface DockItem : NSObject
{
  DockItemKind _kind;
  DockItemState _state;
  NSString *_title;
  NSString *_path;
  NSString *_iconPath;
  NSString *_launchArguments;
  NSString *_badgeLabel;
  NSImage *_icon;
  NSImage *_originalIcon;
  NSDockTile *_dockTile;
  unsigned long _xWindow;
  BOOL _pinned;
  BOOL _gapBefore;
  BOOL _fixed;
  BOOL _missing;
  BOOL _usesDockBehaviorDefaults;
  BOOL _wigglesOnLaunch;
  BOOL _wigglesOnActivation;
  BOOL _wigglesOnAttentionRequest;
}

- (DockItemKind) kind;
- (DockItemState) state;
- (void) setState: (DockItemState)state;
- (NSString *) title;
- (void) setTitle: (NSString *)title;
- (NSString *) path;
- (void) setPath: (NSString *)path;
- (NSString *) launchArguments;
- (void) setLaunchArguments: (NSString *)arguments;
- (NSString *) iconPath;
- (NSImage *) icon;
- (void) setIcon: (NSImage *)icon;
- (void) setIconPath: (NSString *)path;
- (void) setOriginalIcon: (NSImage *)icon;
- (void) restoreOriginalIcon;
- (NSString *) badgeLabel;
- (void) setBadgeLabel: (NSString *)label;
- (NSDockTile *) dockTile;
- (unsigned long) xWindow;
- (void) setXWindow: (unsigned long)xWindow;
- (BOOL) isMissing;
- (BOOL) refreshMissingState;
- (BOOL) gapBefore;
/* A tile NextBSD keeps where it is: it can't be removed or moved. */
- (BOOL) isFixed;
- (void) setFixed: (BOOL)fixed;
+ (id) folderItemWithPath: (NSString *)path title: (NSString *)title icon: (NSImage *)icon;
- (void) setGapBefore: (BOOL)gap;
- (BOOL) isPinned;
- (void) setPinned: (BOOL)pinned;
- (BOOL) usesDockBehaviorDefaults;
- (void) setUsesDockBehaviorDefaults: (BOOL)usesDefaults;
- (BOOL) wigglesOnLaunch;
- (void) setWigglesOnLaunch: (BOOL)wiggles;
- (BOOL) wigglesOnActivation;
- (void) setWigglesOnActivation: (BOOL)wiggles;
- (BOOL) wigglesOnAttentionRequest;
- (void) setWigglesOnAttentionRequest: (BOOL)wiggles;

@end

@interface DockItem (Factory)
+ (id) applicationItemWithPath: (NSString *)path;
+ (id) x11ItemWithTitle: (NSString *)title
                 window: (unsigned long)xWindow
                   icon: (NSImage *)icon
                 hidden: (BOOL)hidden;
+ (id) minimizedWindowItemWithTitle: (NSString *)title
			     window: (unsigned long)window
			       icon: (NSImage *)icon;
@end

@interface DockItem (Icons)

+ (NSString *) x11IconCacheDirectory;
+ (NSString *) x11IconCacheFileNameForIdentifier: (NSString *)identifier;
+ (NSString *) applicationBundlePathForPath: (NSString *)path;

@end
