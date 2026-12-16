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

@implementation DockView (Drawing)

- (BOOL) drawImage: (NSImage *)image
	    inCell: (NSRect)cell
	      size: (CGFloat)size
	     angle: (CGFloat)angle
{
  NSSize imageSize;
  NSRect sourceRect;
  NSRect destRect;

  if (!image || (![[image representations] count] && ![image isValid]))
    {
      return NO;
    }

  imageSize = [image size];
  if (imageSize.width <= 0.0 || imageSize.height <= 0.0)
    {
      NSImageRep *rep = [[image representations] count]
	? [[image representations] objectAtIndex:0] : nil;
      if (rep)
	{
	  imageSize = NSMakeSize([rep pixelsWide], [rep pixelsHigh]);
	  [image setSize:imageSize];
	}
    }

  if (imageSize.width <= 0.0 || imageSize.height <= 0.0)
    {
      return NO;
    }

  sourceRect = NSMakeRect(0, 0, imageSize.width, imageSize.height);
  destRect = [self iconRectInCell:cell size:size];

  if (angle != 0.0)
    {
      NSAffineTransform *transform = [NSAffineTransform transform];

      [NSGraphicsContext saveGraphicsState];
      [transform translateXBy:NSMidX(destRect) yBy:NSMidY(destRect)];
      [transform rotateByDegrees:angle];
      [transform translateXBy:-NSMidX(destRect) yBy:-NSMidY(destRect)];
      [transform concat];
    }

  [image drawInRect:destRect
           fromRect:sourceRect
          operation:NSCompositeSourceOver
           fraction:1.0];
  if (angle != 0.0)
    {
      [NSGraphicsContext restoreGraphicsState];
    }
  return YES;
}


- (void) drawCellBackgroundInCell: (NSRect)cell
{
  NSSize imageSize;
  NSRect sourceRect;

  if (!_usesCellBackgroundTile || !_cellBackgroundImage)
    {
      return;
    }

  imageSize = [_cellBackgroundImage size];
  if (imageSize.width <= 0.0 || imageSize.height <= 0.0)
    {
      NSImageRep *rep = [[_cellBackgroundImage representations] count]
	? [[_cellBackgroundImage representations] objectAtIndex:0] : nil;
      if (!rep)
	{
	  return;
	}
      imageSize = NSMakeSize([rep pixelsWide], [rep pixelsHigh]);
      [_cellBackgroundImage setSize:imageSize];
    }

  sourceRect = NSMakeRect(0.0, 0.0, imageSize.width, imageSize.height);
  [_cellBackgroundImage drawInRect:cell
			  fromRect:sourceRect
			 operation:NSCompositeSourceOver
			  fraction:1.0];
}


- (BOOL) drawImage: (NSImage *)image inCell: (NSRect)cell size: (CGFloat)size
{
  return [self drawImage:image inCell:cell size:size angle:0.0];
}


- (void) drawFallbackIconForItem: (DockItem *)item inCell: (NSRect)cell
{
  CGFloat scale = _cellSize / DockCell;
  NSDictionary *attrs = [NSDictionary dictionaryWithObjectsAndKeys:
				      [NSFont boldSystemFontOfSize:18.0 * scale], NSFontAttributeName,
				 [NSColor colorWithCalibratedWhite:0.95 alpha:1.0], NSForegroundColorAttributeName,
				      nil];
  NSString *title = [[item title] length] ? [item title] : @"?";
  NSString *label = [[title substringToIndex:MIN((NSUInteger)2, [title length])] uppercaseString];
  NSSize size = [label sizeWithAttributes:attrs];

  [label drawAtPoint:NSMakePoint(NSMidX(cell) - size.width / 2.0,
                                 NSMidY(cell) - size.height / 2.0)
      withAttributes:attrs];
}


- (void) drawBadgeForItem: (DockItem *)item inCell: (NSRect)cell iconSize: (CGFloat)size
{
  NSString *badgeLabel = [item badgeLabel];
  NSString *displayString = badgeLabel;
  NSDictionary *attrs;
  NSSize textSize;
  NSSize badgeSize;
  NSRect iconRect;
  NSRect badgeRect;
  CGFloat pad;
  CGFloat minSide;

  if (![badgeLabel length])
    {
      return;
    }

  if ([displayString length] > 5)
    {
      displayString = [NSString stringWithFormat:@"%@...%@",
				[displayString substringToIndex:2],
				[displayString substringFromIndex:
						[displayString length] - 2]];
    }

  pad = MAX(4.0, size / 10.0);
  minSide = MAX(14.0, size / 3.2);
  iconRect = [self iconRectInCell:cell size:size];

  attrs = [NSDictionary dictionaryWithObjectsAndKeys:
			[NSFont boldSystemFontOfSize:MAX(9.0, size / 5.0)],
			NSFontAttributeName,
			[NSColor whiteColor],
			NSForegroundColorAttributeName,
			nil];
  textSize = [displayString sizeWithAttributes:attrs];
  badgeSize = NSMakeSize(MAX(minSide, textSize.width + pad),
			 MAX(minSide, textSize.height + pad / 2.0));
  badgeRect = NSMakeRect(NSMaxX(iconRect) - badgeSize.width,
			 NSMaxY(iconRect) - badgeSize.height,
			 badgeSize.width,
			 badgeSize.height);

  [[NSColor colorWithCalibratedRed:0.82 green:0.05 blue:0.09 alpha:1.0] set];
  [[NSBezierPath bezierPathWithOvalInRect:badgeRect] fill];
  [displayString drawAtPoint:
		   NSMakePoint(NSMidX(badgeRect) - textSize.width / 2.0,
			       NSMidY(badgeRect) - textSize.height / 2.0)
		     withAttributes:attrs];
}


- (void) drawDockTileForItem: (DockItem *)item inCell: (NSRect)cell size: (CGFloat)size
{
  NSImage *icon = [item icon];
  CGFloat angle = 0.0;

  [self drawCellBackgroundInCell:cell];

  if ([item isMissing])
    {
      NSRect rect = [self iconRectInCell:cell size:size];
      NSDictionary *attributes = [NSDictionary dictionaryWithObjectsAndKeys:
        [NSFont boldSystemFontOfSize:size * 0.7], NSFontAttributeName,
        [NSColor whiteColor], NSForegroundColorAttributeName, nil];
      NSSize textSize = [@"?" sizeWithAttributes:attributes];
      [[NSColor colorWithCalibratedWhite:0.35 alpha:0.9] set];
      [[NSBezierPath bezierPathWithRoundedRect:rect
                                     xRadius:size * 0.15
                                     yRadius:size * 0.15] fill];
      [@"?" drawAtPoint:NSMakePoint(NSMidX(rect) - textSize.width / 2.0,
                                    NSMidY(rect) - textSize.height / 2.0)
          withAttributes:attributes];
      return;
    }

  if (![self drawImage:icon inCell:cell size:size angle:angle])
    {
      [self drawFallbackIconForItem:item inCell:cell];
    }
  [self drawBadgeForItem:item inCell:cell iconSize:size];
}


- (void) drawStateForItem: (DockItem *)item inCell: (NSRect)cell
{
  if ([item kind] != DockItemApplication)
    {
      return;
    }
  [self drawRunningState:[item state] != DockItemNotRunning inCell:cell];
}


- (void) drawRunningState: (BOOL)running inCell: (NSRect)cell
{
  CGFloat scale = _cellSize / DockCell;
  CGFloat dotSize = 5.0 * scale;
  CGFloat x;
  CGFloat y = NSMinY(cell) + 2.0 * scale;

  if (_runningIndicatorMode == DockRunningIndicatorModeNotRunningDots)
    {
      NSUInteger i;
      CGFloat iconSize = 46.0 * scale;
      NSRect iconRect = NSMakeRect(NSMidX(cell) - iconSize / 2.0,
				   NSMidY(cell) - iconSize / 2.0,
				   iconSize,
				   iconSize);
      CGFloat spacing = dotSize + 3.0 * scale;
      CGFloat startX;

      if (running)
	{
	  return;
	}

      startX = NSMinX(iconRect) + 2.0 * scale;
      y = NSMinY(iconRect) - 7.0 * scale;

      for (i = 0; i < 3; i++)
	{
	  x = startX + spacing * (CGFloat)i;

	  [[NSColor colorWithCalibratedWhite:0.0 alpha:0.65] set];
	  [[NSBezierPath bezierPathWithOvalInRect:
			   NSMakeRect(x - 1.0, y - 1.0,
				      dotSize + 2.0, dotSize + 2.0)] fill];

	  [[NSColor colorWithCalibratedWhite:0.92 alpha:0.95] set];
	  [[NSBezierPath bezierPathWithOvalInRect:
			   NSMakeRect(x, y, dotSize, dotSize)] fill];
	}
      return;
    }

  if (!running)
    {
      return;
    }

  /* A taskbar marks a running app as Windows 11 does: a short rounded
     line under it. */
  if (_taskbar)
    {
      CGFloat w = 7.0 * scale;
      CGFloat h = MAX(2.0, 3.0 * scale);
      NSRect line = NSMakeRect(floor(NSMidX(cell) - w / 2.0),
                               NSMinY(cell) + 1.0 * scale, w, h);

      [(DockExtraOnLightTaskbar()
	? [NSColor colorWithCalibratedWhite:0.45 alpha:0.95]
	: [NSColor colorWithCalibratedWhite:0.78 alpha:0.95]) set];
      [[NSBezierPath bezierPathWithRoundedRect:line
                                       xRadius:h / 2.0
                                       yRadius:h / 2.0] fill];
      return;
    }

  x = NSMidX(cell) - dotSize / 2.0;

  [[NSColor colorWithCalibratedWhite:0.0 alpha:0.65] set];
  [[NSBezierPath bezierPathWithOvalInRect:
		   NSMakeRect(x - 1.0, y - 1.0, dotSize + 2.0, dotSize + 2.0)] fill];

  [[NSColor colorWithCalibratedWhite:0.92 alpha:0.95] set];
  [[NSBezierPath bezierPathWithOvalInRect:
		   NSMakeRect(x, y, dotSize, dotSize)] fill];
}


- (void) drawTopTile
{
  NSRect cell = [self topTileRect];

  [self drawCellBackgroundInCell:cell];
  [self drawImage:_topTileIcon inCell:cell size:50.0 * (_cellSize / DockCell)];
  [self drawRunningState:_topTileRunning inCell:cell];
}


- (void) drawRecyclerFallbackInCell: (NSRect)cell
{
  NSPoint center = NSMakePoint(NSMidX(cell), NSMidY(cell));
  CGFloat scale = _cellSize / DockCell;
  CGFloat radius = 18.0 * scale;
  NSUInteger i;

  [[NSColor colorWithCalibratedWhite:0.88 alpha:0.95] set];

  for (i = 0; i < 3; i++)
    {
      CGFloat angle = (CGFloat)i * 120.0;
      CGFloat start = angle + 18.0;
      CGFloat end = angle + 92.0;
      CGFloat arrowAngle = end * M_PI / 180.0;
      NSBezierPath *arc = [NSBezierPath bezierPath];
      NSPoint arrowPoint = NSMakePoint(center.x + cos(arrowAngle) * radius,
				       center.y + sin(arrowAngle) * radius);
      NSBezierPath *head = [NSBezierPath bezierPath];

      [arc appendBezierPathWithArcWithCenter:center
				      radius:radius
				  startAngle:start
				    endAngle:end];
      [arc setLineWidth:3.0 * scale];
      [arc stroke];

      [head moveToPoint:arrowPoint];
      [head relativeLineToPoint:NSMakePoint(-8.0 * sin(arrowAngle) -
					    4.0 * cos(arrowAngle),
					    8.0 * cos(arrowAngle) -
					    4.0 * sin(arrowAngle))];
      [head relativeLineToPoint:NSMakePoint(8.0 * cos(arrowAngle),
					    8.0 * sin(arrowAngle))];
      [head closePath];
      [head fill];
    }
}


- (void) drawRecyclerContentsIndicatorInCell: (NSRect)cell
{
  CGFloat dotSize = 8.0 * (_cellSize / DockCell);
  CGFloat x = NSMidX(cell) - dotSize / 2.0;
  CGFloat y = NSMidY(cell) - dotSize / 2.0;

  if (!_recyclerHasContents)
    {
      return;
    }

  [[NSColor colorWithCalibratedWhite:0.0 alpha:0.70] set];
  [[NSBezierPath bezierPathWithOvalInRect:
		   NSMakeRect(x - 1.0, y - 1.0, dotSize + 2.0, dotSize + 2.0)] fill];

  [[NSColor colorWithCalibratedRed:0.10
                             green:0.80
                              blue:0.35
                             alpha:0.96] set];
  [[NSBezierPath bezierPathWithOvalInRect:
		   NSMakeRect(x, y, dotSize, dotSize)] fill];
}


- (void) drawRecyclerTile
{
  NSRect cell = [self recyclerTileRect];
  CGFloat angle = 0.0;
  NSImage *standardRecyclerIcon = [self standardRecyclerIcon];
  NSImage *recyclerIcon = standardRecyclerIcon ? standardRecyclerIcon : _recyclerIcon;

  [self drawCellBackgroundInCell:cell];
  if (![self drawImage:recyclerIcon
		 inCell:cell
		   size:46.0 * (_cellSize / DockCell)
		  angle:angle])
    {
      if (angle != 0.0)
	{
	  NSAffineTransform *transform = [NSAffineTransform transform];

	  [NSGraphicsContext saveGraphicsState];
	  [transform translateXBy:NSMidX(cell) yBy:NSMidY(cell)];
	  [transform rotateByDegrees:angle];
	  [transform translateXBy:-NSMidX(cell) yBy:-NSMidY(cell)];
	  [transform concat];
	  [self drawRecyclerFallbackInCell:cell];
	  [NSGraphicsContext restoreGraphicsState];
	}
      else
	{
	  [self drawRecyclerFallbackInCell:cell];
	}
    }
  if (!standardRecyclerIcon)
    {
      [self drawRecyclerContentsIndicatorInCell:cell];
    }
}


- (void) drawDropIndicator
{
  NSRect cell;
  NSRect slot;
  CGFloat thickness = 3.0;

  if ((!_draggingPaths && _draggedItemIndex == NSNotFound) ||
      _dropIndex == NSNotFound ||
      _dropIndex > [_items count])
    {
      return;
    }

  /* An open drop slot in the kept apps: an empty tile outline in it,
   * and the mark at its start. */
  slot = [self dropSlotRect];
  if (!NSIsEmptyRect(slot))
    {
      NSRect outline = NSInsetRect(slot, floor(slot.size.width * 0.12),
				   floor(slot.size.height * 0.12));
      CGFloat radius = floor(outline.size.width * 0.18);
      NSBezierPath *path = [NSBezierPath bezierPathWithRoundedRect:outline
							   xRadius:radius
							   yRadius:radius];
      CGFloat dashes[2] = { 4.0, 3.0 };

      [[NSColor colorWithCalibratedWhite:1.0 alpha:0.14] set];
      [path fill];
      [path setLineWidth:1.5];
      [path setLineDash:dashes count:2 phase:0.0];
      [[NSColor colorWithCalibratedWhite:0.95 alpha:0.80] set];
      [path stroke];
      cell = slot;
    }
  /* In a Dock that fills its edge the mark goes right after the item
   * before it (or the Workspace tile), so that dropping at the end of a
   * section marks that section rather than the far side of the gap
   * after it (or the Recycler, across the flexible gap). */
  else if (_fillsColumn)
    {
      if (_dropIndex > 0)
	{
	  NSPoint origin = [self cellOriginAtIndex:_dropIndex - 1];
	  cell = NSMakeRect(origin.x, origin.y, _cellSize, _cellSize);
	}
      else
	{
	  cell = [self topTileRect];
	}
      if (_horizontal)
	cell.origin.x += _cellSize + _dockGap;
      else
	cell.origin.y -= _cellSize + _dockGap;
    }
  /* After the last item: before the Recycler. */
  else if (_dropIndex < [_items count] || _fillsColumn)
    {
      NSPoint origin = [self cellOriginAtIndex:_dropIndex];
      cell = NSMakeRect(origin.x, origin.y, _cellSize, _cellSize);
    }
  else
    {
      cell = [self recyclerTileRect];
    }

  [[NSColor colorWithCalibratedWhite:0.95 alpha:0.95] set];
  if (_horizontal)
    {
      NSRectFill(NSMakeRect(NSMinX(cell) - _dockGap / 2.0 - thickness / 2.0,
			    NSMinY(cell) + 8.0,
			    thickness,
			    NSHeight(cell) - 16.0));
    }
  else
    {
      NSRectFill(NSMakeRect(NSMinX(cell) + 8.0,
			    NSMaxY(cell) + _dockGap / 2.0 - thickness / 2.0,
			    NSWidth(cell) - 16.0,
			    thickness));
    }
}


- (NSRect) separatorRectBeforeIndex: (NSUInteger)index
{
  NSPoint origin;
  NSRect previousCell;
  NSRect nextCell;
  /* The line keeps its proportions when the tiles shrink to fit. */
  CGFloat inset = floor(DockSeparatorInset * _cellSize / DockCell);
  CGFloat x;
  CGFloat y;

  if (index > [_items count])
    {
      return NSZeroRect;
    }

  if (index == [self openDropSlotIndex])
    {
      /* The kept apps' open drop slot comes before the divider. */
      previousCell = [self dropSlotRect];
    }
  else if (index > 0)
    {
      origin = [self cellOriginAtIndex:index - 1];
      previousCell = NSMakeRect(origin.x, origin.y, _cellSize, _cellSize);
    }
  else
    {
      previousCell = [self topTileRect];
    }

  if (index < [_items count] || _fillsColumn)
    {
      /* In a Dock that fills its edge the last section ends right
       * after its last item, not at the Recycler across the gap. */
      origin = [self cellOriginAtIndex:index];
      nextCell = NSMakeRect(origin.x, origin.y, _cellSize, _cellSize);
    }
  else
    {
      nextCell = [self recyclerTileRect];
    }

  if (_horizontal)
    {
      x = floor((NSMaxX(previousCell) + NSMinX(nextCell)) / 2.0);
      return NSMakeRect(x, NSMinY(nextCell) + inset,
                        1.0, NSHeight(nextCell) - 2.0 * inset);
    }
  else
    {
      y = floor((NSMinY(previousCell) + NSMaxY(nextCell)) / 2.0);
      return NSMakeRect(NSMinX(nextCell) + inset, y,
                        NSWidth(nextCell) - 2.0 * inset, 1.0);
    }
}


- (NSRect) sectionSeparatorRectAtEnd: (BOOL)atEnd
{
  if (_pinnedItemCount >= [_items count]) return NSZeroRect;
  return [self separatorRectBeforeIndex:atEnd ? [_items count] : _pinnedItemCount];
}


/*
 * Where separators go, as item indexes (a separator before the item, or
 * after the last one). In a Dock that fills its edge: before the running
 * apps that aren't kept and before the minimized windows, each only when
 * its section has something in it; the extras sit across the flexible
 * gap and need none. Otherwise: around everything after the pinned
 * apps, and between the running apps and the minimized windows.
 */
- (NSArray *) sectionBoundaryIndexes
{
  NSMutableArray *result = [NSMutableArray array];
  NSUInteger count = [_items count];
  NSUInteger firstWindow;
  NSUInteger i;

  if (_fillsColumn)
    {
      for (i = _pinnedItemCount; i < count; i++)
	{
	  if ([self sectionStartsAtIndex:i])
	    {
	      [result addObject:[NSNumber numberWithUnsignedInteger:i]];
	    }
	}
      return result;
    }
  if (_pinnedItemCount >= count)
    {
      return result;
    }
  firstWindow = [self firstMinimizedWindowIndex];
  [result addObject:[NSNumber numberWithUnsignedInteger:_pinnedItemCount]];
  if (firstWindow > _pinnedItemCount && firstWindow < count)
    {
      [result addObject:[NSNumber numberWithUnsignedInteger:firstWindow]];
    }
  [result addObject:[NSNumber numberWithUnsignedInteger:count]];
  return result;
}


- (void) drawSeparatorBeforeIndex: (NSUInteger)index
{
  [[NSColor colorWithCalibratedWhite:1.0 alpha:0.55] set];
  NSRectFill([self separatorRectBeforeIndex:index]);
}


- (void) drawDockSeparators
{
  NSArray *boundaries = [self sectionBoundaryIndexes];
  NSUInteger i;

  if (!_showsSeparators)
    {
      return;
    }
  for (i = 0; i < [boundaries count]; i++)
    {
      [self drawSeparatorBeforeIndex:
	      [[boundaries objectAtIndex:i] unsignedIntegerValue]];
    }
}


- (void) drawDockBorder
{
  NSRect bounds;
  NSBezierPath *path;

  if (!_showsBorder)
    {
      return;
    }

  bounds = NSInsetRect([self bounds], 0.5, 0.5);
  path = [NSBezierPath bezierPathWithRect:bounds];
  [path setLineWidth:1.0];
  [[NSColor colorWithCalibratedWhite:1.0 alpha:0.60] set];
  [path stroke];
}


/* The icons, separators and Recycler are windows of their own (see
 * DockView+IconWindows.m); this view is clear, or with the panel the
 * panel behind them: the background color at the Dock's transparency,
 * rounded, as macOS's Dock is. Tiles (common_Tile, the NeXTSTEP look)
 * stand on their own, with no panel. */
- (void) drawRect: (NSRect)dirtyRect
{
  NSRectFillUsingOperation(dirtyRect, NSCompositeClear);
  /* A taskbar: the background color across the whole bar, nearly
     opaque as Windows 11's is, with a faint line along its inner edge. */
  if (_taskbar)
    {
      NSRect bounds = [self bounds];
      CGFloat alpha = MAX(0.88, _backgroundAlpha);
      BOOL atBottom = NSMinY([[self window] frame]) < 1.0;
      NSRect line = atBottom
        ? NSMakeRect(0, NSMaxY(bounds) - 1.0, NSWidth(bounds), 1.0)
        : NSMakeRect(0, 0, NSWidth(bounds), 1.0);

      if (DockExtraOnLightTaskbar())
	{
	  /* Light: Windows 11's light taskbar, #f3f3f3 a little see-through,
	     a hairline where it meets the desktop (nextbsd/nextbsd#959). */
	  [[NSColor colorWithCalibratedRed:0xf3 / 255.0 green:0xf3 / 255.0
				      blue:0xf3 / 255.0 alpha:0.92] set];
	  NSRectFill(bounds);
	  [[NSColor colorWithCalibratedWhite:0.0 alpha:0.12] set];
	  NSRectFillUsingOperation(line, NSCompositeSourceOver);
	  return;
	}
      [[_backgroundColor colorWithAlphaComponent:
         [_backgroundColor alphaComponent] * alpha] set];
      NSRectFill(bounds);
      [[NSColor colorWithCalibratedWhite:1.0 alpha:0.10] set];
      NSRectFillUsingOperation(line, NSCompositeSourceOver);
      return;
    }
  if (!_showsPanel || _usesCellBackgroundTile || _backgroundAlpha <= 0.0)
    {
      return;
    }

  NSRect bounds = NSInsetRect([self bounds], 0.5, 0.5);
  CGFloat radius = MIN(16.0, MIN(NSWidth(bounds), NSHeight(bounds)) * 0.25);
  NSBezierPath *panel = [NSBezierPath bezierPathWithRoundedRect:bounds
                                                        xRadius:radius
                                                        yRadius:radius];

  [[_backgroundColor colorWithAlphaComponent:
     [_backgroundColor alphaComponent] * _backgroundAlpha] set];
  [panel fill];
  [[NSColor colorWithCalibratedWhite:1.0 alpha:0.12] set];
  [panel setLineWidth:1.0];
  [panel stroke];
}


@end
