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

@class DockItem;

/* In a Dock that fills its screen edge, the empty space that sets each
 * section (kept apps, other running apps, minimized windows, the Dock
 * extras) off from the one before it, as a fraction of a cell. */
#define DockSectionGapFraction 0.25

/* Keeps the separate icon windows ordered with the dock on GNUstep. */
@interface DockWindow : NSWindow
@end

typedef enum
  {
    DockRunningIndicatorModeRunningDot = 0,
    DockRunningIndicatorModeNotRunningDots = 1
  } DockRunningIndicatorMode;

/* Where a Dock on WindowServer sits along its screen edge (the
 * DockAlignment default): in the middle, sized to what's in it, as on
 * macOS, or filling the edge from its start. */
typedef enum
  {
    DockAlignmentCenter = 0,
    DockAlignmentStart = 1
  } DockAlignment;

@protocol DockViewDelegate
- (void) dockViewDidReceivePaths: (NSArray *)paths;
- (void) dockViewDidReceivePaths: (NSArray *)paths
			 atIndex: (NSUInteger)index;
- (void) dockViewDidReceivePathsInRecycler: (NSArray *)paths;
- (void) dockViewDidActivateItem: (DockItem *)item;
- (void) dockViewDidActivateTopIcon;
- (void) dockViewDidActivateRecycler;
- (void) dockViewDidMoveItemFromIndex: (NSUInteger)fromIndex
                              toIndex: (NSUInteger)toIndex;
- (void) dockViewDidRemoveItemAtIndex: (NSUInteger)index;
- (BOOL) dockView: (id)dockView canRemoveItemAtIndex: (NSUInteger)index;
- (BOOL) dockView: (id)dockView itemIsKeptInDock: (DockItem *)item;
- (void) dockView: (id)dockView didToggleKeepInDockForItem: (DockItem *)item;
- (BOOL) dockView: (id)dockView itemIsOpenAtLogin: (DockItem *)item;
- (void) dockView: (id)dockView didToggleOpenAtLoginForItem: (DockItem *)item;
- (void) dockView: (id)dockView didShowItemInFileViewer: (DockItem *)item;
- (BOOL) dockView: (id)dockView canRestoreItem: (DockItem *)item;
- (NSArray *) dockView: (id)dockView minimizedWindowsForItem: (DockItem *)item;
- (void) dockView: (id)dockView restoreWindows: (NSArray *)windows
          forItem: (DockItem *)item;
- (void) dockView: (id)dockView didQuitItem: (DockItem *)item;
/* The item's windows for its menu, front to back: dictionaries with
 * window (NSNumber), title, minimized and key (NSNumber BOOLs). Empty
 * where the Dock can't see windows (X11). */
- (NSArray *) dockView: (id)dockView windowsForItem: (DockItem *)item;
- (void) dockView: (id)dockView activateWindow: (NSNumber *)window
	  forItem: (DockItem *)item;
- (void) dockViewDidEmptyRecycler: (id)dockView;
/* The user dragged a Dock extra: the status area's new order. */
- (void) dockView: (id)dockView didReorderExtras: (NSArray *)extras;
/* A Dock sized to its contents needs another length: it makes room
 * for a drop slot, or the drag ended (-reservesDropSlot). */
- (void) dockViewDidChangeContentLength: (id)dockView;
@end

@interface DockView : NSView
{
  NSMutableArray *_items;
  NSMutableDictionary *_iconWindows;
  NSWindow *_tooltipWindow;
  BOOL _syncingIconWindows;
  id _delegate;
  BOOL _draggingPaths;
  BOOL _performedDragOperation;
  NSPasteboard *_dragPasteboard;
  NSImage *_topTileIcon;
  BOOL _topTileRunning;
  NSImage *_recyclerIcon;
  NSImage *_cellBackgroundImage;
  NSColor *_backgroundColor;
  CGFloat _backgroundAlpha;
  CGFloat _cellSize;
  CGFloat _dockGap;
  CGFloat _dockPad;
  CGFloat _hoverIconScale;
  NSTimeInterval _tooltipDelay;
  BOOL _usesCellBackgroundTile;
  BOOL _usesClassicTile;
  BOOL _allowsGaps;
  BOOL _showsBorder;
  BOOL _showsSeparators;
  BOOL _showsPanel;
  BOOL _taskbar;
  BOOL _magnifiesHoveredIcons;
  DockRunningIndicatorMode _runningIndicatorMode;
  BOOL _recyclerHasContents;
  BOOL _horizontal;
  NSTimer *_tooltipTimer;
  NSTimer *_wiggleTimer;
  NSTimer *_recyclerWiggleTimer;
  DockItem *_wiggleItem;
  NSTimeInterval _wiggleStartTime;
  BOOL _wiggleRepeatsUntilAcknowledged;
  NSTimeInterval _recyclerWiggleStartTime;
  NSInteger _hoveredItemIndex;
  NSInteger _tooltipItemIndex;
  NSTrackingRectTag _trackingRectTag;
  NSPoint _mouseDownPoint;
  NSUInteger _mouseDownItemIndex;
  NSUInteger _draggedItemIndex;
  NSUInteger _dropIndex;
  NSUInteger _pinnedItemCount;
  NSUInteger _lastMouseDownIndex;
  NSTimeInterval _lastMouseDownTime;
  BOOL _singleClickLaunchesApplications;
  BOOL _fillsColumn;
  BOOL _sizesToContent;
  BOOL _reservesDropSlot;
  /* The Dock extras in the status area (see DockExtra.h), top to
   * bottom, and a count per extra of its redraw requests, so that its
   * tile is drawn again only when it asked. */
  NSMutableArray *_extras;
  NSMutableDictionary *_extraGenerations;
}

- (void) setDelegate: (id)delegate;
- (void) setItems: (NSArray *)items;
- (void) setPinnedItemCount: (NSUInteger)count;
- (void) setBackgroundColor: (NSColor *)color;
- (void) setBackgroundAlpha: (CGFloat)alpha;
- (void) setShowsBorder: (BOOL)showsBorder;
- (BOOL) showsBorder;
/* The lines between the Dock's sections (kept apps, running apps,
 * minimized windows, extras); the sections keep their gaps without them. */
- (void) setShowsSeparators: (BOOL)showsSeparators;
- (BOOL) showsSeparators;
/* A see-through panel behind the icons (the background color at the
 * background alpha), as macOS's Dock has; never with cell tiles. */
- (void) setShowsPanel: (BOOL)showsPanel;
- (BOOL) showsPanel;
/* The Windows style: along the bottom, as Windows 11's taskbar, a bar
 * across the whole edge with the apps in its middle, the extras and the
 * Recycler at its right end, and a short line under a running app. */
- (void) setTaskbar: (BOOL)taskbar;
- (BOOL) taskbar;
- (void) setRunningIndicatorMode: (DockRunningIndicatorMode)mode;
/* The top tile's icon: Workspace's, or the GNUstep logo when nil. */
- (void) setTopTileIcon: (NSImage *)icon;
/* Whether Workspace, the top tile's app, is running: the tile shows the
 * running indicator like any other application's. */
- (void) setTopTileRunning: (BOOL)running;
- (DockRunningIndicatorMode) runningIndicatorMode;
- (void) setRecyclerHasContents: (BOOL)hasContents;
- (void) setIconCellSize: (CGFloat)cellSize
		     gap: (CGFloat)gap
		 padding: (CGFloat)padding;
- (void) setMagnifiesHoveredIcons: (BOOL)magnifies;
- (BOOL) magnifiesHoveredIcons;
- (void) setHoverIconScale: (CGFloat)scale;
- (CGFloat) hoverIconScale;
- (void) setTooltipDelay: (NSTimeInterval)delay;
- (NSTimeInterval) tooltipDelay;
- (void) setSingleClickLaunchesApplications: (BOOL)singleClickLaunches;
- (BOOL) singleClickLaunchesApplications;
- (void) setUsesCellBackgroundTile: (BOOL)usesTile;
- (void) setAllowsGaps: (BOOL)allows;
- (BOOL) usesCellBackgroundTile;
/* The tile drawn behind each icon: GNUstep's own common_Tile.tiff, the
 * original NeXTSTEP grey tile (the Original NeXT Dock style), or the
 * theme's common_Tile (the NeXT style). */
- (void) setUsesClassicTile: (BOOL)classic;
- (BOOL) usesClassicTile;
- (void) setHorizontal: (BOOL)horizontal;
- (BOOL) isHorizontal;
/*
 * The NextBSD column (WindowServer sessions): the view fills the whole
 * screen edge, top to bottom (left to right in a row): the top tile
 * and the pinned apps, the running apps that aren't pinned, the
 * minimized windows (each non-empty section set off by an empty gap
 * with a thin divider), a flexible gap that takes the rest and accepts
 * drops, the status area for Dock extras, and the Recycler fixed at
 * the end. Otherwise the Recycler follows the last item.
 */
- (void) setFillsColumn: (BOOL)fills;
- (BOOL) fillsColumn;
/*
 * A column or row that is centred on its edge (DockAlignmentCenter)
 * rather than filling it: laid out as above, but its window is only as
 * long as what's in it, so the flexible gap is one section gap, and a
 * divider sets the Recycler off from the items when there are no
 * extras, as macOS sets off its Trash.
 */
- (void) setSizesToContent: (BOOL)sizesToContent;
- (BOOL) sizesToContent;
/* Whether a Dock sized to its contents makes room for a drop slot in
 * the kept apps, which takes a cell: from when one opens until the
 * drag ends, so that the Dock doesn't shrink under the pointer. */
- (BOOL) reservesDropSlot;

@end

@interface DockView (Extras)
/*
 * The status area's Dock extras, top to bottom (objects conforming to
 * DockExtra): one tile each, right before the Recycler, along the
 * Dock (down a column or across a row) when it fills its screen edge.
 * A click shows the extra's menu, a double-click opens it (when
 * it can), the scroll wheel goes to it, and dragging moves it within the
 * status area only: it can't be dragged out or into the Recycler.
 */
- (void) setExtras: (NSArray *)extras;
- (NSArray *) extras;
/* Draw an extra's tile again: it asked for it. */
- (void) setNeedsDisplayForExtra: (id)extra;
/* An extra's tile in screen coordinates; NSZeroRect when it has none. */
- (NSRect) screenFrameForExtra: (id)extra;
/* Where a panel (or menu) of this size goes for an extra: beside its
 * tile, toward the middle of the screen whichever edge the Dock is on,
 * and on the screen. In screen coordinates. */
- (NSRect) frameForPanelOfSize: (NSSize)size besideExtra: (id)extra;
@end

@interface DockView (Wiggle)
- (void) startWiggleForItem: (DockItem *)item;
- (void) startAttentionWiggleForItem: (DockItem *)item;
- (void) acknowledgeWiggleForItem: (DockItem *)item;
- (void) startRecyclerWiggle;
@end

@interface DockView (Layout)
- (NSRect) topTileRect;
- (NSRect) recyclerTileRect;
- (NSPoint) cellOriginAtIndex: (NSUInteger)index;
- (NSSize) cellSize;
@end

@interface DockView (IconWindows)
- (void) repairIconWindowStacking;

@end
