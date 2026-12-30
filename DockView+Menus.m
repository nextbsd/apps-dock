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

#import "DockViewPrivate.h"

@implementation DockView (Menus)

- (NSMenuItem *) menuItemWithTitle: (NSString *)title
                            action: (SEL)action
                              item: (DockItem *)item
{
  NSMenuItem *menuItem;

  menuItem = AUTORELEASE([[NSMenuItem alloc] initWithTitle:title
						    action:action
					     keyEquivalent:@""]);
  [menuItem setTarget:self];
  [menuItem setRepresentedObject:item];
  return menuItem;
}


/* A minimized window in the Dock: its title, and Restore. */
- (NSMenu *) menuForMinimizedWindowItem: (DockItem *)item
{
  NSMenu *menu = AUTORELEASE([[NSMenu alloc] initWithTitle:NSLocalizedString(@"Window", nil)]);
  NSMenuItem *menuItem;

  [menu setAutoenablesItems:NO];
  menuItem = [self menuItemWithTitle:[item title] action:NULL item:item];
  [menuItem setEnabled:NO];
  [menu addItem:menuItem];
  [menu addItem:[NSMenuItem separatorItem]];
  menuItem = [self menuItemWithTitle:NSLocalizedString(@"Restore", nil) action:@selector(restoreItem:)
				item:item];
  [menuItem setRepresentedObject:
	      [NSDictionary dictionaryWithObjectsAndKeys:
			      item, @"item",
			      [NSArray arrayWithObject:
				  [NSNumber numberWithUnsignedLong:[item xWindow]]],
			      @"windows", nil]];
  [menu addItem:menuItem];
  return menu;
}


/*
 * The app's windows, front to back, at the top of its menu, when the
 * delegate can see them (NextBSD's WindowServer): choosing one brings it
 * forward, or restores it if it's minimized. The key window is checked;
 * minimized ones are marked with a diamond, as on macOS.
 */
- (void) addWindowListForItem: (DockItem *)item toMenu: (NSMenu *)menu
{
  NSArray *windows = nil;
  NSUInteger i;

  if ([_delegate respondsToSelector:@selector(dockView:windowsForItem:)])
    {
      windows = [_delegate dockView:self windowsForItem:item];
    }
  if (![windows count])
    {
      return;
    }
  for (i = 0; i < [windows count]; i++)
    {
      NSDictionary *window = [windows objectAtIndex:i];
      NSString *title = [window objectForKey:@"title"];
      NSMenuItem *menuItem;

      if ([[window objectForKey:@"minimized"] boolValue])
	{
	  title = [NSString stringWithFormat:@"%C %@", (unichar)0x25C6, title];
	}
      menuItem = [self menuItemWithTitle:title
				  action:@selector(activateItemWindow:)
				    item:item];
      [menuItem setRepresentedObject:
		  [NSDictionary dictionaryWithObjectsAndKeys:
				  item, @"item",
				  [window objectForKey:@"window"], @"window",
				  nil]];
      [menuItem setState:[[window objectForKey:@"key"] boolValue]
		? NSOnState : NSOffState];
      [menu addItem:menuItem];
    }
  [menu addItem:[NSMenuItem separatorItem]];
}


- (NSMenu *) menuForDockItem: (DockItem *)item
{
  NSMenu *menu = AUTORELEASE([[NSMenu alloc] initWithTitle:
				 [[item title] length] ? [item title] : NSLocalizedString(@"Application", nil)]);
  NSMenuItem *menuItem;
  BOOL hasPath = [[item path] length] > 0;
  BOOL openAtLogin = NO;

  if ([item kind] == DockItemMinimizedWindow)
    {
      return [self menuForMinimizedWindowItem:item];
    }
  /* The Preferences tile's menu is its list, whichever button opens it. */
  if ([item kind] == DockItemFolder
      && [_delegate respondsToSelector:@selector(preferencesMenu)])
    {
      return [_delegate performSelector:@selector(preferencesMenu)];
    }
  [self addWindowListForItem:item toMenu:menu];

  if ([_delegate respondsToSelector:
		 @selector(dockView:itemIsOpenAtLogin:)])
    {
      openAtLogin = [_delegate dockView:self itemIsOpenAtLogin:item];
    }
  /* Plain actions, never checked: Keep in Dock puts the tile with the
   * kept apps; Remove from Dock takes it out of them (a running app
   * then stays with the running apps until it quits). The one that
   * already applies does nothing. */
  /* On a taskbar (the Windows style) they're Windows' words. */
  menuItem = [self menuItemWithTitle:(_taskbar ? NSLocalizedString(@"Pin to taskbar", nil)
				      : NSLocalizedString(@"Keep in Dock", nil))
			      action:@selector(keepItemInDock:)
				item:item];
  [menu addItem:menuItem];
  menuItem = [self menuItemWithTitle:(_taskbar ? NSLocalizedString(@"Unpin from taskbar", nil)
				      : NSLocalizedString(@"Remove from Dock", nil))
			      action:@selector(removeItemFromDock:)
				item:item];
  [menu addItem:menuItem];

  menuItem = [self menuItemWithTitle:NSLocalizedString(@"Open At Login", nil)
                              action:@selector(toggleOpenAtLogin:)
                                item:item];
  [menuItem setState: (openAtLogin ? NSOnState : NSOffState)];
  [menuItem setEnabled:hasPath];
  [menu addItem:menuItem];

  menuItem = [self menuItemWithTitle:NSLocalizedString(@"Show In File Viewer", nil)
                              action:@selector(showItemInFileViewer:)
                                item:item];
  [menuItem setEnabled:hasPath];
  [menu addItem:menuItem];

  {
    NSArray *windows = nil;
    NSMutableArray *identifiers = [NSMutableArray array];
    NSUInteger i;
    NSMenu *restoreMenu = AUTORELEASE([[NSMenu alloc] initWithTitle:NSLocalizedString(@"Restore", nil)]);

    [restoreMenu setAutoenablesItems:NO];
    if ([_delegate respondsToSelector:@selector(dockView:minimizedWindowsForItem:)])
      windows = [_delegate dockView:self minimizedWindowsForItem:item];
    for (i = 0; i < [windows count]; i++)
      {
        NSDictionary *window = [windows objectAtIndex:i];
        NSNumber *identifier = [window objectForKey:@"window"];
        [identifiers addObject:identifier];
        menuItem = [self menuItemWithTitle:[window objectForKey:@"title"]
                                  action:@selector(restoreItem:) item:item];
        [menuItem setRepresentedObject:[NSDictionary dictionaryWithObjectsAndKeys:
          item, @"item", [NSArray arrayWithObject:identifier], @"windows", nil]];
        [restoreMenu addItem:menuItem];
      }
    menuItem = [self menuItemWithTitle:NSLocalizedString(@"Restore", nil) action:@selector(restoreItem:) item:item];
    [menuItem setRepresentedObject:[NSDictionary dictionaryWithObjectsAndKeys:
      item, @"item", identifiers, @"windows", nil]];
    [menuItem setEnabled:([identifiers count] > 0 ||
      ([_delegate respondsToSelector:@selector(dockView:canRestoreItem:)] &&
       [_delegate dockView:self canRestoreItem:item]))];
    if ([identifiers count] > 1)
      {
        NSMenuItem *restoreAll = [self menuItemWithTitle:NSLocalizedString(@"Restore All", nil)
                                            action:@selector(restoreItem:) item:item];
        [restoreAll setRepresentedObject:[menuItem representedObject]];
        [restoreMenu addItem:[NSMenuItem separatorItem]];
        [restoreMenu addItem:restoreAll];
        [menuItem setSubmenu:restoreMenu];
      }
    [menu addItem:menuItem];
  }

  menuItem = [self menuItemWithTitle:NSLocalizedString(@"Quit", nil)
                              action:@selector(quitItem:)
                                item:item];
  [menu addItem:menuItem];

  return menu;
}


- (NSMenu *) menuForRecycler
{
  NSMenu *menu = AUTORELEASE([[NSMenu alloc] initWithTitle:NSLocalizedString(@"Recycler", nil)]);
  NSMenuItem *menuItem;

  menuItem = AUTORELEASE([[NSMenuItem alloc] initWithTitle:NSLocalizedString(@"Empty Recycler", nil)
                                                    action:@selector(emptyRecycler:)
                                             keyEquivalent:@""]);
  [menuItem setTarget:self];
  [menu addItem:menuItem];
  return menu;
}


- (BOOL) itemIsKeptInDock: (DockItem *)item
{
  if ([_delegate respondsToSelector:@selector(dockView:itemIsKeptInDock:)])
    {
      return [_delegate dockView:self itemIsKeptInDock:item];
    }
  return [item isPinned];
}

- (void) keepItemInDock: (id)sender
{
  DockItem *item = [sender representedObject];

  if (![self itemIsKeptInDock:item] &&
      [_delegate respondsToSelector:
		   @selector(dockView:didToggleKeepInDockForItem:)])
    {
      [_delegate dockView:self didToggleKeepInDockForItem:item];
    }
}

- (void) removeItemFromDock: (id)sender
{
  DockItem *item = [sender representedObject];

  if ([self itemIsKeptInDock:item] &&
      [_delegate respondsToSelector:
		   @selector(dockView:didToggleKeepInDockForItem:)])
    {
      [_delegate dockView:self didToggleKeepInDockForItem:item];
    }
}

- (void) toggleOpenAtLogin: (id)sender
{
  DockItem *item = [sender representedObject];

  if ([_delegate respondsToSelector:
		 @selector(dockView:didToggleOpenAtLoginForItem:)])
    {
      [_delegate dockView:self didToggleOpenAtLoginForItem:item];
    }
}


- (void) showItemInFileViewer: (id)sender
{
  DockItem *item = [sender representedObject];

  if ([_delegate respondsToSelector:
		 @selector(dockView:didShowItemInFileViewer:)])
    {
      [_delegate dockView:self didShowItemInFileViewer:item];
    }
}


- (BOOL) validateMenuItem: (id<NSMenuItem>)menuItem
{
  if ([menuItem action] == @selector(restoreItem:))
    {
      NSDictionary *selection = [menuItem representedObject];
      return [[selection objectForKey:@"windows"] count] > 0 ||
        ([_delegate respondsToSelector:@selector(dockView:canRestoreItem:)] &&
         [_delegate dockView:self canRestoreItem:[selection objectForKey:@"item"]]);
    }
  return [menuItem isEnabled];
}


- (void) restoreItem: (id)sender
{
  NSDictionary *selection = [sender representedObject];

  if ([_delegate respondsToSelector:@selector(dockView:restoreWindows:forItem:)])
    {
      [_delegate dockView:self restoreWindows:[selection objectForKey:@"windows"]
                 forItem:[selection objectForKey:@"item"]];
    }
}


- (void) activateItemWindow: (id)sender
{
  NSDictionary *selection = [sender representedObject];

  if ([_delegate respondsToSelector:@selector(dockView:activateWindow:forItem:)])
    {
      [_delegate dockView:self activateWindow:[selection objectForKey:@"window"]
		  forItem:[selection objectForKey:@"item"]];
    }
}


- (void) quitItem: (id)sender
{
  DockItem *item = [sender representedObject];

  if ([_delegate respondsToSelector:@selector(dockView:didQuitItem:)])
    {
      [_delegate dockView:self didQuitItem:item];
    }
}


- (void) emptyRecycler: (id)sender
{
  if ([_delegate respondsToSelector:@selector(dockViewDidEmptyRecycler:)])
    {
      [_delegate dockViewDidEmptyRecycler:self];
    }
}


@end
