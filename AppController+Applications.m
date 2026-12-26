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

#import "AppControllerPrivate.h"

@implementation AppController (Applications)

- (void) loadPersistedApplications
{
  NSInteger i;
  BOOL droppedCoreService = NO;

  [_applicationStore loadPersistedApplicationsIntoItems:_items];
  [self insertPreferencesItem];
  for (i = [_items count] - 1; i >= 0; i--)
    {
      NSString *path = [[_items objectAtIndex:i] path];

      if ([self applicationBundlePathIsCoreService:path])
        {
          /* Pinned by an older dock: forget it for good. */
          [_items removeObjectAtIndex:i];
          droppedCoreService = YES;
        }
      else if ([self applicationBundlePathIsWorkspace:path])
        {
          [_items removeObjectAtIndex:i];
        }
    }
  if (droppedCoreService)
    {
      [self savePersistedApplications];
    }
}

- (void) savePersistedApplications
{
  [_applicationStore savePersistedApplicationsFromItems:_items];
}

- (void) playDockRemovalSoundIfEnabled
{
  if (_playsSoundOnRemove)
    {
      [[NSSound soundNamed:@"Pop"] play];
    }
}

- (id) persistedApplicationRecordForItem: (DockItem *)item
{
  return [_applicationStore persistedApplicationRecordForItem:item];
}

- (NSString *) persistedApplicationPathFromRecord: (id)record
{
  return [_applicationStore persistedApplicationPathFromRecord:record];
}

- (NSString *) persistedApplicationArgumentsFromRecord: (id)record
{
  return [_applicationStore persistedApplicationArgumentsFromRecord:record];
}

- (BOOL) dockHasApplicationPath: (NSString *)path
{
  return [_applicationStore items:_items haveApplicationPath:path];
}

/*
 * The Preferences tile (nextbsd/nextbsd#852): right after the Workspace
 * tile, always there, never removed or moved. A click lists the settings
 * apps in /System/Applications/Preferences; choosing one opens it.
 */
- (NSString *) preferencesFolderPath
{
  return @"/System/Applications/Preferences";
}

- (NSImage *) preferencesIcon
{
  static NSImage *icon = nil;

  if (icon == nil)
    {
      NSString *path = [[NSBundle mainBundle] pathForResource:@"Preferences"
						       ofType:@"png"];
      if (path != nil)
	icon = [[NSImage alloc] initWithContentsOfFile:path];
      if (icon == nil)
	icon = RETAIN([[NSWorkspace sharedWorkspace]
			iconForFile:[self preferencesFolderPath]]);
    }
  return icon;
}

- (void) insertPreferencesItem
{
  BOOL isDir = NO;
  NSUInteger i;

  for (i = 0; i < [_items count]; i++)
    if ([(DockItem *)[_items objectAtIndex:i] kind] == DockItemFolder)
      return;
  if (![[NSFileManager defaultManager] fileExistsAtPath:[self preferencesFolderPath]
					    isDirectory:&isDir] || !isDir)
    return;
  [_items insertObject:[DockItem folderItemWithPath:[self preferencesFolderPath]
					      title:NSLocalizedString(@"Preferences", nil)
					       icon:[self preferencesIcon]]
	       atIndex:0];
}

/* The settings apps by name, each with its icon; then the folder. */
- (NSMenu *) preferencesMenu
{
  NSMenu *menu = AUTORELEASE([[NSMenu alloc] initWithTitle:NSLocalizedString(@"Preferences", nil)]);
  NSString *folder = [self preferencesFolderPath];
  NSArray *names = [[[NSFileManager defaultManager] directoryContentsAtPath:folder]
		     sortedArrayUsingSelector:@selector(localizedCaseInsensitiveCompare:)];
  NSUInteger i;
  NSMenuItem *menuItem;

  [menu setAutoenablesItems:NO];
  for (i = 0; i < [names count]; i++)
    {
      NSString *name = [names objectAtIndex:i];
      NSString *path = [folder stringByAppendingPathComponent:name];
      NSImage *icon;

      if (![[name pathExtension] isEqual:@"app"])
	continue;
      menuItem = AUTORELEASE([[NSMenuItem alloc]
			       initWithTitle:[name stringByDeletingPathExtension]
				      action:@selector(openSettingsApplication:)
			       keyEquivalent:@""]);
      [menuItem setTarget:self];
      [menuItem setRepresentedObject:path];
      icon = [[[NSWorkspace sharedWorkspace] iconForFile:path] copy];
      if (icon != nil)
	{
	  [icon setScalesWhenResized:YES];
	  [icon setSize:NSMakeSize(16, 16)];
	  [menuItem setImage:AUTORELEASE(icon)];
	}
      [menu addItem:menuItem];
    }
  [menu addItem:[NSMenuItem separatorItem]];
  menuItem = AUTORELEASE([[NSMenuItem alloc] initWithTitle:NSLocalizedString(@"Open Preferences Folder", nil)
						    action:@selector(openPreferencesFolder:)
					     keyEquivalent:@""]);
  [menuItem setTarget:self];
  [menu addItem:menuItem];
  return menu;
}

- (void) openSettingsApplication: (id)sender
{
  [[NSWorkspace sharedWorkspace] launchApplication:[sender representedObject]];
}

- (void) openPreferencesFolder: (id)sender
{
  [[NSWorkspace sharedWorkspace] selectFile:nil
		   inFileViewerRootedAtPath:[self preferencesFolderPath]];
}

- (void) popUpPreferencesMenuInView: (NSView *)view
{
  NSEvent *event = [NSApp currentEvent];

  if (event == nil || view == nil)
    return;
  [NSMenu popUpContextMenu:[self preferencesMenu] withEvent:event forView:view];
}

- (NSUInteger) pinnedApplicationCount
{
  NSUInteger count = 0;
  NSUInteger i;

  for (i = 0; i < [_items count]; i++)
    {
      DockItem *item = [_items objectAtIndex:i];

      if ([item isPinned])
	{
	  count++;
	}
    }

  return count;
}

- (NSString *) normalizedPath: (NSString *)path
{
  return [_applicationScanner normalizedPath:path];
}

- (NSArray *) commandSearchPathComponents
{
  return [_applicationScanner commandSearchPathComponents];
}

- (NSString *) procFilesystemPath
{
  return [_applicationScanner procFilesystemPath];
}

- (NSString *) procPathForProcessIdentifierString: (NSString *)identifier
{
  return [_applicationScanner procPathForProcessIdentifierString:identifier];
}

- (BOOL) path: (NSString *)path isEqualToOrDescendantOfPath: (NSString *)parentPath
{
  return [_applicationScanner path:path isEqualToOrDescendantOfPath:parentPath];
}

- (NSString *) executablePathForApplicationPath: (NSString *)path
{
  return [_applicationScanner executablePathForApplicationPath:path];
}

- (NSString *) firstCommandTokenFromString: (NSString *)string
{
  return [_applicationScanner firstCommandTokenFromString:string];
}

- (NSString *) pathForExecutableCommand: (NSString *)command
{
  return [_applicationScanner pathForExecutableCommand:command];
}

- (NSString *) executablePathForDesktopFile: (NSString *)path
{
  return [_applicationScanner executablePathForDesktopFile:path];
}

- (BOOL) stringIsProcessIdentifier: (NSString *)string
{
  return [_applicationScanner stringIsProcessIdentifier:string];
}

- (NSArray *) runningProcessExecutablePaths
{
  return [_applicationScanner runningProcessExecutablePaths];
}

- (NSString *) executablePathForProcessIdentifier: (NSNumber *)processIdentifier
{
  return [_applicationScanner executablePathForProcessIdentifier:processIdentifier];
}

- (NSArray *) runningProcessIdentifiersForApplicationItem: (DockItem *)item
{
  return [_applicationScanner runningProcessIdentifiersForApplicationItem:item];
}

- (BOOL) applicationItem: (DockItem *)item matchesRunningProcessPath: (NSString *)processPath
{
  return [_applicationScanner applicationItem:item
		   matchesRunningProcessPath:processPath];
}

- (BOOL) applicationItemHasRunningProcess: (DockItem *)item
				    paths: (NSArray *)processPaths
{
  return [_applicationScanner applicationItemHasRunningProcess:item
							paths:processPaths];
}

- (DockItem *) transientApplicationItemMatchingBundlePath: (NSString *)path
{
  NSString *normalizedPath = [self normalizedPath:path];
  NSUInteger i;

  if (![normalizedPath length])
    {
      return nil;
    }

  for (i = 0; i < [_items count]; i++)
    {
      DockItem *item = [_items objectAtIndex:i];
      NSString *itemBundlePath;

      if ([item kind] == DockItemApplication &&
	  ![item isPinned] &&
	  [[self normalizedPath:[item path]] isEqualToString:normalizedPath])
	{
	  return item;
	}

      itemBundlePath = [DockItem applicationBundlePathForPath:[item path]];
      if ([item kind] == DockItemApplication &&
	  ![item isPinned] &&
	  [itemBundlePath length] &&
	  [[self normalizedPath:itemBundlePath] isEqualToString:normalizedPath])
	{
	  return item;
	}
    }

  return nil;
}

- (DockItem *) applicationItemMatchingProcessIdentifier: (NSNumber *)processIdentifier
{
  NSString *processPath;
  NSUInteger i;

  if (![processIdentifier isKindOfClass:[NSNumber class]])
    {
      return nil;
    }

  processPath = [self executablePathForProcessIdentifier:processIdentifier];
  if (![processPath length])
    {
      return nil;
    }

  for (i = 0; i < [_items count]; i++)
    {
      DockItem *item = [_items objectAtIndex:i];

      if ([item kind] == DockItemApplication &&
	  [self applicationItem:item matchesRunningProcessPath:processPath])
	{
	  return item;
	}
    }

  return nil;
}

- (DockItem *) transientApplicationItemForProcessIdentifier: (NSNumber *)processIdentifier
{
  NSString *processPath;
  NSString *bundlePath;
  DockItem *item;

  if (![processIdentifier isKindOfClass:[NSNumber class]])
    {
      return nil;
    }

  processPath = [self executablePathForProcessIdentifier:processIdentifier];
  bundlePath = [DockItem applicationBundlePathForPath:processPath];
  if (![bundlePath length] ||
      [self applicationBundlePathIsBuiltIn:bundlePath] ||
      [self dockHasApplicationPath:bundlePath])
    {
      return nil;
    }

  item = [self transientApplicationItemMatchingBundlePath:bundlePath];
  if (item)
    {
      return item;
    }

  [self forgetLegacyKeepInDockForApplicationPath:bundlePath];
  item = [DockItem applicationItemWithPath:bundlePath];
  [item setPinned:NO];
  [item setState:DockItemRunning];
  [_items addObject:item];
  return item;
}

- (NSString *) executablePathForX11WindowTitle: (NSString *)title
{
  NSString *lowerTitle = [title lowercaseString];
  NSArray *processPaths;
  NSUInteger i;

  if (![lowerTitle length])
    {
      return nil;
    }

  processPaths = [self runningProcessExecutablePaths];
  for (i = 0; i < [processPaths count]; i++)
    {
      NSString *path = [processPaths objectAtIndex:i];
      NSString *name = [[path lastPathComponent] lowercaseString];
      NSString *nameWithoutExtension =
	[[[path lastPathComponent] stringByDeletingPathExtension] lowercaseString];

      if (([name length] && [name isEqualToString:lowerTitle]) ||
	  ([nameWithoutExtension length] &&
	   [nameWithoutExtension isEqualToString:lowerTitle]))
	{
	  return path;
	}
    }

  return nil;
}

- (void) resolvePathForX11WindowItem: (DockItem *)item
{
  NSString *path;

  if ([item kind] != DockItemX11Window || [[item path] length])
    {
      return;
    }

  path = [self executablePathForX11WindowTitle:[item title]];
  if ([path length])
    {
      [item setPath:path];
    }
}

- (void) resolvePathsForX11WindowItems
{
  NSUInteger i;

  for (i = 0; i < [_items count]; i++)
    {
      [self resolvePathForX11WindowItem:[_items objectAtIndex:i]];
    }
}


- (BOOL) applicationBundlePathIsDock: (NSString *)path
{
  NSString *candidateBundlePath = [DockItem applicationBundlePathForPath:path];
  NSString *bundlePath = [self normalizedPath:
				 [candidateBundlePath length] ? candidateBundlePath : path];
  NSString *mainBundlePath = [self normalizedPath:[[NSBundle mainBundle] bundlePath]];
  NSString *bundleName = [[bundlePath lastPathComponent] lowercaseString];

  if (![bundlePath length])
    {
      return NO;
    }

  if ([mainBundlePath length] && [bundlePath isEqualToString:mainBundlePath])
    {
      return YES;
    }

  /* DockWM.app is its old name. */
  return [bundleName isEqualToString:@"dock.app"]
    || [bundleName isEqualToString:@"dockwm.app"];
}

/* Workspace is the dock's top tile, so it is never also an item and can't be
 * removed. FileViewer.app is its old name. */
- (BOOL) applicationBundlePathIsWorkspace: (NSString *)path
{
  NSString *bundlePath = [DockItem applicationBundlePathForPath:path];
  NSString *bundleName = [[([bundlePath length] ? bundlePath : path)
			    lastPathComponent] lowercaseString];

  return [bundleName isEqualToString:@"workspace.app"] ||
    [bundleName isEqualToString:@"fileviewer.app"];
}

/* As on macOS, apps under /System/Library/CoreServices (loginwindow and the
 * like) are system UI and never appear in the dock. */
- (BOOL) applicationBundlePathIsCoreService: (NSString *)path
{
  NSString *bundlePath = [DockItem applicationBundlePathForPath:path];

  return [_applicationScanner
	   path:([bundlePath length] ? bundlePath : path)
	   isEqualToOrDescendantOfPath:@"/System/Library/CoreServices"];
}

/* Workspace.app from the first Applications folder that has it, else from
 * a Library's CoreServices (/System/Library/CoreServices, where the
 * NextBSD-desktop package installs it), or nil. A copy in ~/Applications
 * comes first, as the login session starts that one. */
- (NSString *) workspaceApplicationPath
{
  NSMutableArray *paths = [NSMutableArray arrayWithArray:
    NSSearchPathForDirectoriesInDomains(NSApplicationDirectory,
					NSAllDomainsMask,
					YES)];
  NSArray *libraries = NSSearchPathForDirectoriesInDomains(NSLibraryDirectory,
							   NSAllDomainsMask,
							   YES);
  NSUInteger i;

  for (i = 0; i < [libraries count]; i++)
    {
      [paths addObject:[[libraries objectAtIndex:i]
			 stringByAppendingPathComponent:@"CoreServices"]];
    }
  for (i = 0; i < [paths count]; i++)
    {
      NSString *path = [[paths objectAtIndex:i]
			 stringByAppendingPathComponent:@"Workspace.app"];

      if ([[NSFileManager defaultManager] fileExistsAtPath:path])
	{
	  return path;
	}
    }
  return nil;
}

- (NSImage *) workspaceIcon
{
  NSString *path = [self workspaceApplicationPath];

  return [path length] ? [[NSWorkspace sharedWorkspace] iconForFile:path] : nil;
}

/* As on macOS, an app whose Info.plist says LSUIElement (or
 * LSBackgroundOnly) is an agent: it has no Dock item while it runs.
 * Screenshot.app is one: the screenshot keys start it, and it shows
 * only its toolbar and pictures. */
- (BOOL) applicationBundlePathIsAgent: (NSString *)path
{
  NSString *bundlePath = [DockItem applicationBundlePathForPath:path];
  NSDictionary *info;

  if (![bundlePath length])
    {
      return NO;
    }
  info = [[NSBundle bundleWithPath:bundlePath] infoDictionary];
  return [[info objectForKey:@"LSUIElement"] boolValue] ||
    [[info objectForKey:@"LSBackgroundOnly"] boolValue];
}

/* Apps that never get an item of their own: Dock and Workspace, which the
 * dock shows itself, the system UI in CoreServices, which it never
 * shows, and agents. */
- (BOOL) applicationBundlePathIsBuiltIn: (NSString *)path
{
  return [self applicationBundlePathIsDock:path] ||
    [self applicationBundlePathIsWorkspace:path] ||
    [self applicationBundlePathIsCoreService:path] ||
    [self applicationBundlePathIsAgent:path];
}

- (void) rememberLaunchedApplicationPath: (NSString *)path
{
  NSString *normalizedPath = [self normalizedPath:path];
  NSString *executablePath = [self executablePathForApplicationPath:path];

  if ([normalizedPath length])
    {
      [_launchedApplicationPaths addObject:normalizedPath];
    }
  if ([executablePath length])
    {
      [_launchedApplicationPaths addObject:executablePath];
    }
}

- (BOOL) windowPathMatchesLaunchedApplication: (NSString *)path
{
  NSString *normalizedPath = [self normalizedPath:path];
  NSString *bundlePath = [DockItem applicationBundlePathForPath:path];
  NSString *normalizedBundlePath = [self normalizedPath:bundlePath];

  if ([normalizedPath length] &&
      [_launchedApplicationPaths containsObject:normalizedPath])
    {
      return YES;
    }

  if ([normalizedBundlePath length] &&
      [_launchedApplicationPaths containsObject:normalizedBundlePath])
    {
      return YES;
    }

  return NO;
}

- (NSArray *) openAtLoginApplicationPaths
{
  return [_applicationStore openAtLoginApplicationPaths];
}

- (BOOL) applicationPathIsOpenAtLogin: (NSString *)path
{
  return [_applicationStore applicationPathIsOpenAtLogin:path];
}

- (void) setApplicationPath: (NSString *)path openAtLogin: (BOOL)openAtLogin
{
  [_applicationStore setApplicationPath:path openAtLogin:openAtLogin];
}

- (BOOL) canRemoveDockItemAtIndex: (NSUInteger)index
{
  DockItem *item;

  if (index >= [_items count])
    {
      return NO;
    }

  item = [_items objectAtIndex:index];
  /* A minimized window leaves the Dock when it's restored. */
  if ([item kind] == DockItemMinimizedWindow)
    {
      return NO;
    }
  if ([item kind] == DockItemApplication || [item kind] == DockItemX11Window)
    {
      if ([item state] != DockItemNotRunning)
	{
	  return NO;
	}

      [self resolvePathForX11WindowItem:item];
      if ([[item path] length] &&
	  [self applicationItemHasRunningProcess:item
					   paths:[self runningProcessExecutablePaths]])
	{
	  return NO;
	}
    }

  return YES;
}


- (DockItem *) itemForXWindow: (unsigned long)xWindow
{
  NSUInteger i;

  for (i = 0; i < [_items count]; i++)
    {
      DockItem *item = [_items objectAtIndex:i];
      if ([item xWindow] == xWindow)
	{
	  return item;
	}
    }
  return nil;
}

- (DockItem *) itemForApplicationIconWindow: (unsigned long)xWindow
{
  return [_applicationIconManager itemForApplicationIconWindow:xWindow];
}

- (void) setApplicationIconWindow: (unsigned long)xWindow forItem: (DockItem *)item
{
  [_applicationIconManager setApplicationIconWindow:xWindow forItem:item];
}

- (void) removeApplicationIconWindowsForItem: (DockItem *)item
{
  [_applicationIconManager removeApplicationIconWindowsForItem:item];
}

- (void) restoreApplicationItemAfterExit: (DockItem *)item
{
  [item setState:DockItemNotRunning];
  [item setXWindow:0];
  [item restoreOriginalIcon];
  [item setBadgeLabel:nil];
  [self removeApplicationIconWindowsForItem:item];
}

- (NSUInteger) indexForItem: (DockItem *)targetItem
{
  NSUInteger i;

  for (i = 0; i < [_items count]; i++)
    {
      if ([_items objectAtIndex:i] == targetItem)
	{
	  return i;
	}
    }

  return NSNotFound;
}

- (DockItem *) applicationItemMatchingTitle: (NSString *)title
{
  NSString *windowTitle = [title lowercaseString];
  NSUInteger i;

  if (![windowTitle length])
    {
      return nil;
    }

  for (i = 0; i < [_items count]; i++)
    {
      DockItem *item = [_items objectAtIndex:i];
      NSString *appTitle;

      if ([item kind] != DockItemApplication)
	{
	  continue;
	}

      appTitle = [[item title] lowercaseString];
      if ([appTitle length] &&
	  ([windowTitle rangeOfString:appTitle].location != NSNotFound ||
	   [appTitle rangeOfString:windowTitle].location != NSNotFound))
	{
	  return item;
	}
    }

  return nil;
}

- (DockItem *) applicationItemMatchingExecutablePath: (NSString *)path
{
  NSString *windowPath = [self normalizedPath:path];
  NSString *windowName = [[windowPath lastPathComponent] lowercaseString];
  NSUInteger i;

  if (![windowPath length])
    {
      return nil;
    }

  for (i = 0; i < [_items count]; i++)
    {
      DockItem *item = [_items objectAtIndex:i];
      NSString *itemPath;
      NSString *executablePath;
      NSString *itemName;
      NSString *executableName;

      if ([item kind] != DockItemApplication)
	{
	  continue;
	}

      itemPath = [self normalizedPath:[item path]];
      executablePath = [self executablePathForApplicationPath:[item path]];
      itemName = [[[[item path] lastPathComponent]
		    stringByDeletingPathExtension] lowercaseString];
      executableName = [[executablePath lastPathComponent] lowercaseString];

      if (([itemPath length] && [windowPath isEqualToString:itemPath]) ||
	  ([executablePath length] && [windowPath isEqualToString:executablePath]) ||
	  ([windowName length] && [windowName isEqualToString:itemName]) ||
	  ([windowName length] && [windowName isEqualToString:executableName]) ||
	  ([itemPath length] &&
	   [[[itemPath pathExtension] lowercaseString] isEqualToString:@"app"] &&
	   [self path:windowPath isEqualToOrDescendantOfPath:itemPath]))
	{
	  return item;
	}
    }

  return nil;
}

@end
