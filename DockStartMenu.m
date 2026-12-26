/*
 * Dock
 *
 * Copyright (C) 2026 Joseph Maloney <pkgdemonteam@gmail.com>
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

#import "DockStartMenu.h"
#import <GNUstepBase/GNUstep.h>

#include <sys/socket.h>
#include <sys/un.h>
#include <string.h>
#include <unistd.h>

#define StartWidth 640.0
#define StartHeight 448.0
#define StartPad 28.0
#define StartColumns 6
#define StartCellHeight 86.0
#define StartRowHeight 40.0
#define StartBarHeight 62.0

/* loginwindow's control socket (apps-loginwindow, LWAppDelegate.m). */
#define StartControlSocket "/var/run/loginwindow/control"

static NSString *const StartPinnedKey = @"StartPinnedApplications";

static BOOL
StartIsLight(void)
{
  NSDictionary *global = [[NSUserDefaults standardUserDefaults]
			   persistentDomainForName:NSGlobalDomain];
  return [[global objectForKey:@"NBAppearance"] isEqual:@"light"];
}

static NSColor *
StartColor(unsigned dark, unsigned light)
{
  unsigned v = StartIsLight() ? light : dark;
  return [NSColor colorWithCalibratedRed:((v >> 16) & 255) / 255.0
				   green:((v >> 8) & 255) / 255.0
				    blue:(v & 255) / 255.0
				   alpha:1.0];
}

/* The settings apps, which search calls settings. */
static NSSet *
StartSettingsNames(void)
{
  static NSSet *names;
  if (names == nil)
    names = [[NSSet alloc] initWithObjects:@"Bluetooth", @"Date & Time",
	@"Displays", @"Energy", @"Keyboard", @"Language & Region", @"Mouse",
	@"Network", @"Printers", @"Sound", @"Trackpad", @"Users & Login",
	@"Webcam", nil];
  return names;
}

/* Asks loginwindow for "logout", "restart" or "shutdown"; YES if it said ok. */
static BOOL
StartAskLoginWindow(const char *what)
{
  struct sockaddr_un sun;
  char answer[16] = "";
  int s = socket(AF_UNIX, SOCK_STREAM, 0);
  BOOL ok = NO;

  if (s < 0)
    return NO;
  memset(&sun, 0, sizeof(sun));
  sun.sun_family = AF_UNIX;
  strlcpy(sun.sun_path, StartControlSocket, sizeof(sun.sun_path));
  if (connect(s, (struct sockaddr *)&sun, sizeof(sun)) == 0)
    {
      char line[32];
      snprintf(line, sizeof(line), "%s\n", what);
      if (write(s, line, strlen(line)) > 0
	  && read(s, answer, sizeof(answer) - 1) > 0)
	ok = strncmp(answer, "ok", 2) == 0;
    }
  close(s);
  return ok;
}

@interface DockStartView : NSView
{
  DockStartMenu *_owner;
  NSMutableArray *_items;	/* {kind, path, title, rect} */
  NSInteger _hover;
  CGFloat _scroll;
  BOOL _powerOpen;		/* the power button's flyout */
  NSDictionary *_pinFor;	/* the app a right click opened Pin/Unpin for */
  NSPoint _pinAt;
}
- (id) initWithFrame: (NSRect)frame menu: (DockStartMenu *)menu;
- (void) reload;
@end

@interface DockStartMenu (Private)
- (NSArray *) applications;
- (NSArray *) pinnedApplications;
- (BOOL) isPinned: (NSString *)path;
- (void) setApplication: (NSString *)path pinned: (BOOL)flag;
- (NSString *) query;
- (BOOL) showsAllApps;
- (void) setShowsAllApps: (BOOL)flag;
- (void) openItem: (NSDictionary *)item;
- (void) logOut: (id)sender;
- (void) restart: (id)sender;
- (void) shutDown: (id)sender;
@end

@implementation DockStartMenu

- (id) initWithTarget: (id)target fileViewerAction: (SEL)action
{
  NSRect frame = NSMakeRect(0, 0, StartWidth, StartHeight);

  self = [super initWithContentRect:frame
			  styleMask:NSBorderlessWindowMask
			    backing:NSBackingStoreBuffered
			      defer:YES];
  if (self == nil)
    return nil;
  _target = target;
  _openFileViewer = action;
  /* Above the taskbar, but not a menu's level: those never become key
     (libs-back), and the search field needs the keys. */
  [self setLevel:NSModalPanelWindowLevel];
  [self setOpaque:NO];
  [self setBackgroundColor:[NSColor clearColor]];
  [self setHasShadow:YES];
  [self setReleasedWhenClosed:NO];
  [self setHidesOnDeactivate:NO];
  [self setAcceptsMouseMovedEvents:YES];
  [self setExcludedFromWindowsMenu:YES];

  _content = [[DockStartView alloc] initWithFrame:frame menu:self];
  [self setContentView:_content];
  RELEASE(_content);

  _search = [[NSTextField alloc]
	      initWithFrame:NSMakeRect(StartPad + 34, 27,
				       StartWidth - 2 * StartPad - 48, 26)];
  [_search setBordered:NO];
  [_search setBezeled:NO];
  [_search setDrawsBackground:YES];
  [_search setFocusRingType:NSFocusRingTypeNone];
  [_search setFont:[NSFont systemFontOfSize:14]];
  [[_search cell] setPlaceholderString:NSLocalizedString(@"Search apps, files and settings", nil)];
  [_search setDelegate:(id)self];
  [_search setTarget:self];
  [_search setAction:@selector(searchReturn:)];
  [_content addSubview:_search];
  RELEASE(_search);

  [[NSNotificationCenter defaultCenter]
      addObserver:self
	 selector:@selector(windowDidResignKey:)
	     name:NSWindowDidResignKeyNotification
	   object:self];
  return self;
}

- (void) dealloc
{
  [[NSNotificationCenter defaultCenter] removeObserver:self];
  DEALLOC;
}

- (BOOL) canBecomeKeyWindow
{
  return YES;
}

- (BOOL) canBecomeMainWindow
{
  return NO;
}

/* Above the taskbar, centred: the screen's visible frame leaves the Dock
   out. */
- (void) toggle
{
  NSRect visible, frame;

  if ([self isVisible])
    {
      [self close];
      return;
    }
  visible = [[NSScreen mainScreen] visibleFrame];
  frame = NSMakeRect(floor(NSMidX(visible) - StartWidth / 2),
		     NSMinY(visible) + 12, StartWidth, StartHeight);
  [self setFrame:frame display:NO];
  [_search setStringValue:@""];
  [_search setTextColor:StartColor(0xeef0f4, 0x1d1f24)];
  [_search setBackgroundColor:StartColor(0x15171c, 0xffffff)];
  _allApps = NO;
  [(DockStartView *)_content reload];
  [NSApp activateIgnoringOtherApps:YES];
  [self makeKeyAndOrderFront:nil];
  [self makeFirstResponder:_search];
}

- (void) close
{
  [self orderOut:nil];
}

- (void) windowDidResignKey: (NSNotification *)note
{
  if ([self isVisible])
    [self close];
}

- (void) cancelOperation: (id)sender
{
  [self close];
}

/* GNUstep's field editor sends Escape as complete:. */
- (BOOL) control: (NSControl *)control textView: (NSTextView *)view
  doCommandBySelector: (SEL)command
{
  if (sel_isEqual(command, @selector(cancelOperation:))
      || sel_isEqual(command, @selector(complete:)))
    {
      [self close];
      return YES;
    }
  return NO;
}

- (void) controlTextDidChange: (NSNotification *)note
{
  [(DockStartView *)_content reload];
}

/* Return opens the first result. */
- (void) searchReturn: (id)sender
{
  [(DockStartView *)_content performSelector:@selector(openFirst)];
}

- (NSString *) query
{
  return [[_search stringValue] stringByTrimmingCharactersInSet:
	    [NSCharacterSet whitespaceCharacterSet]];
}

- (BOOL) showsAllApps
{
  return _allApps;
}

- (void) setShowsAllApps: (BOOL)flag
{
  _allApps = flag;
  [(DockStartView *)_content reload];
}

/* Every app, by name: /System/Applications, its Preferences folder (the
   settings apps), /Local/Applications and ~/Applications, each once (links
   to an app count as the app). */
- (NSArray *) applications
{
  NSArray *folders = [NSArray arrayWithObjects:@"/System/Applications",
      @"/System/Applications/Preferences",
      @"/Local/Applications",
      [NSHomeDirectory() stringByAppendingPathComponent:@"Applications"], nil];
  NSMutableDictionary *found = [NSMutableDictionary dictionary];
  NSFileManager *fm = [NSFileManager defaultManager];
  NSUInteger i, j;

  for (i = 0; i < [folders count]; i++)
    {
      NSString *folder = [folders objectAtIndex:i];
      NSArray *names = [fm directoryContentsAtPath:folder];
      for (j = 0; j < [names count]; j++)
	{
	  NSString *name = [names objectAtIndex:j];
	  NSString *path, *real;
	  if (![[name pathExtension] isEqual:@"app"])
	    continue;
	  path = [folder stringByAppendingPathComponent:name];
	  real = [path stringByResolvingSymlinksInPath];
	  if ([found objectForKey:real] == nil)
	    [found setObject:[NSDictionary dictionaryWithObjectsAndKeys:
		@"app", @"kind", real, @"path",
		[name stringByDeletingPathExtension], @"title", nil]
		      forKey:real];
	}
    }
  return [[found allValues] sortedArrayUsingDescriptors:
      [NSArray arrayWithObject:AUTORELEASE([[NSSortDescriptor alloc]
	  initWithKey:@"title" ascending:YES
	     selector:@selector(localizedCaseInsensitiveCompare:)])]];
}

/* The pinned apps' paths: the user's, else NextBSD's own. */
- (NSArray *) pinnedPaths
{
  NSArray *paths = [[NSUserDefaults standardUserDefaults]
		     arrayForKey:StartPinnedKey];
  NSUInteger i;

  if (paths == nil)
    {
      /* NextBSD's own apps; the settings apps are a search or All
	 apps away, and anyone can pin the ones they use. */
      NSArray *names = [NSArray arrayWithObjects:@"Terminal", @"TextEdit",
	  @"Software", @"Update", nil];
      NSMutableArray *defaults = [NSMutableArray array];
      for (i = 0; i < [names count]; i++)
	[defaults addObject:[NSString stringWithFormat:
	    @"/System/Applications/%@.app", [names objectAtIndex:i]]];
      paths = defaults;
    }
  return paths;
}

- (BOOL) isPinned: (NSString *)path
{
  return [[self pinnedPaths] containsObject:path];
}

/* Pin to Start adds the app at the end; Unpin takes it out. The list is
   the user's from then on (StartPinnedApplications). */
- (void) setApplication: (NSString *)path pinned: (BOOL)flag
{
  NSMutableArray *paths = [NSMutableArray arrayWithArray:[self pinnedPaths]];
  NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];

  [paths removeObject:path];
  if (flag)
    [paths addObject:path];
  [defaults setObject:paths forKey:StartPinnedKey];
  [defaults synchronize];
  [(DockStartView *)_content reload];
}

/* The pinned apps that are installed. File Viewer comes first and always
   stays: it opens a File Viewer, as the cube does elsewhere. */
- (NSArray *) pinnedApplications
{
  NSArray *paths = [self pinnedPaths];
  NSMutableArray *pinned = [NSMutableArray array];
  NSFileManager *fm = [NSFileManager defaultManager];
  NSUInteger i;

  [pinned addObject:[NSDictionary dictionaryWithObjectsAndKeys:
      @"fileviewer", @"kind", NSLocalizedString(@"File Viewer", nil), @"title", nil]];
  /* Preferences, right after it and always there, as in the Dock
     (nextbsd/nextbsd#852): it lists the settings apps. */
  if ([fm fileExistsAtPath:@"/System/Applications/Preferences"])
    [pinned addObject:[NSDictionary dictionaryWithObjectsAndKeys:
	@"preferences", @"kind", NSLocalizedString(@"Preferences", nil), @"title", nil]];
  for (i = 0; i < [paths count] && [pinned count] < 3 * StartColumns; i++)
    {
      NSString *path = [paths objectAtIndex:i];
      if ([path isKindOfClass:[NSString class]] && [fm fileExistsAtPath:path])
	[pinned addObject:[NSDictionary dictionaryWithObjectsAndKeys:
	    @"app", @"kind", path, @"path",
	    [[path lastPathComponent] stringByDeletingPathExtension], @"title",
	    nil]];
    }
  return pinned;
}

- (void) openItem: (NSDictionary *)item
{
  NSString *kind = [item objectForKey:@"kind"];
  NSString *path = [item objectForKey:@"path"];

  if ([kind isEqual:@"allapps"])
    {
      [self setShowsAllApps:![self showsAllApps]];
      return;
    }
  if ([kind isEqual:@"power"])
    return;
  if ([kind isEqual:@"preferences"])
    {
      if ([_target respondsToSelector:@selector(popUpPreferencesMenuInView:)])
	[_target performSelector:@selector(popUpPreferencesMenuInView:)
		      withObject:[self contentView]];
      [self close];
      return;
    }
  [self close];
  if ([kind isEqual:@"fileviewer"])
    [_target performSelector:_openFileViewer];
  else if ([kind isEqual:@"app"])
    [[NSWorkspace sharedWorkspace] launchApplication:path];
  else if (path != nil)
    [[NSWorkspace sharedWorkspace] openFile:path];
}

/* As a Mac asks: are you sure? Then loginwindow does it. */
- (void) power: (const char *)what title: (NSString *)title
       message: (NSString *)message button: (NSString *)button
{
  [self close];
  if (NSRunAlertPanel(title, @"%@", button, NSLocalizedString(@"Cancel", nil), nil, message)
      != NSAlertDefaultReturn)
    return;
  if (!StartAskLoginWindow(what))
    NSRunAlertPanel(title, NSLocalizedString(@"The login window didn’t answer, so nothing was "
		    @"done.", nil), @"OK", nil, nil);
}

- (void) logOut: (id)sender
{
  [self power:"logout"
	title:[NSString stringWithFormat:NSLocalizedString(@"Log out %@?", nil), NSFullUserName()]
      message:NSLocalizedString(@"Your apps will quit, and any unsaved changes will be lost.", nil)
       button:NSLocalizedString(@"Log Out", nil)];
}

- (void) restart: (id)sender
{
  [self power:"restart" title:NSLocalizedString(@"Restart now?", nil)
      message:NSLocalizedString(@"Your apps will quit, and any unsaved changes will be lost.", nil)
       button:NSLocalizedString(@"Restart", nil)];
}

- (void) shutDown: (id)sender
{
  [self power:"shutdown" title:NSLocalizedString(@"Shut down now?", nil)
      message:NSLocalizedString(@"Your apps will quit, and any unsaved changes will be lost.", nil)
       button:NSLocalizedString(@"Shut Down", nil)];
}

@end

@implementation DockStartView

- (id) initWithFrame: (NSRect)frame menu: (DockStartMenu *)menu
{
  self = [super initWithFrame:frame];
  if (self != nil)
    {
      _owner = menu;
      _items = [[NSMutableArray alloc] init];
      _hover = -1;
    }
  return self;
}

- (void) dealloc
{
  RELEASE(_items);
  RELEASE(_pinFor);
  DEALLOC;
}

- (BOOL) isFlipped
{
  return YES;
}

- (BOOL) acceptsFirstMouse: (NSEvent *)event
{
  return YES;
}

- (void) addItem: (NSDictionary *)item rect: (NSRect)rect
{
  NSMutableDictionary *entry = [NSMutableDictionary dictionaryWithDictionary:item];
  [entry setObject:[NSValue valueWithRect:rect] forKey:@"rect"];
  [_items addObject:entry];
}

/* What the menu shows now, and where: search results, All apps, or the
   pinned apps. */
- (void) reload
{
  NSString *query = [_owner query];
  CGFloat top = 78, y;
  NSUInteger i;

  [_items removeAllObjects];
  _hover = -1;
  if ([query length] > 0)
    _powerOpen = NO;
  if (_powerOpen)
    DESTROY(_pinFor);
  if ([query length] > 0)
    {
      NSMutableArray *results = [NSMutableArray array];
      NSArray *apps = [_owner applications];
      NSArray *folders = [NSArray arrayWithObjects:@"Desktop", @"Documents",
					       @"Downloads", nil];
      NSFileManager *fm = [NSFileManager defaultManager];
      for (i = 0; i < [apps count]; i++)
	if ([[[apps objectAtIndex:i] objectForKey:@"title"]
		rangeOfString:query options:NSCaseInsensitiveSearch].location
	    != NSNotFound)
	  [results addObject:[apps objectAtIndex:i]];
      for (i = 0; i < [folders count] && [results count] < 10; i++)
	{
	  NSString *folder = [NSHomeDirectory() stringByAppendingPathComponent:
						 [folders objectAtIndex:i]];
	  NSArray *names = [fm directoryContentsAtPath:folder];
	  NSUInteger j;
	  for (j = 0; j < [names count] && [results count] < 10; j++)
	    {
	      NSString *name = [names objectAtIndex:j];
	      if ([name hasPrefix:@"."]
		  || [name rangeOfString:query
				 options:NSCaseInsensitiveSearch].location
		     == NSNotFound)
		continue;
	      [results addObject:[NSDictionary dictionaryWithObjectsAndKeys:
		  @"file", @"kind",
		  [folder stringByAppendingPathComponent:name], @"path",
		  name, @"title", [folders objectAtIndex:i], @"where", nil]];
	    }
	}
      y = top;
      for (i = 0; i < [results count] && i < 12; i++, y += StartRowHeight)
	[self addItem:[results objectAtIndex:i]
		 rect:NSMakeRect(StartPad - 8, y, StartWidth - 2 * StartPad + 16,
				 StartRowHeight - 4)];
      if ([results count] > 0)
	_hover = 0;
    }
  else if ([_owner showsAllApps])
    {
      NSArray *apps = [_owner applications];
      [self addItem:[NSDictionary dictionaryWithObjectsAndKeys:
	  @"allapps", @"kind", NSLocalizedString(@"Back", nil), @"title", nil]
	       rect:NSMakeRect(StartWidth - StartPad - 86, top, 86, 24)];
      y = top + 34 - _scroll;
      for (i = 0; i < [apps count]; i++, y += StartRowHeight)
	if (y >= top + 30 && y + StartRowHeight <= StartHeight - StartBarHeight)
	  [self addItem:[apps objectAtIndex:i]
		   rect:NSMakeRect(StartPad - 8, y, StartWidth - 2 * StartPad + 16,
				   StartRowHeight - 4)];
    }
  else
    {
      NSArray *pinned = [_owner pinnedApplications];
      CGFloat cell = (StartWidth - 2 * 18) / StartColumns;
      [self addItem:[NSDictionary dictionaryWithObjectsAndKeys:
	  @"allapps", @"kind", NSLocalizedString(@"All apps", nil), @"title", nil]
	       rect:NSMakeRect(StartWidth - StartPad - 86, top, 86, 24)];
      for (i = 0; i < [pinned count]; i++)
	[self addItem:[pinned objectAtIndex:i]
		 rect:NSMakeRect(18 + (i % StartColumns) * cell,
				 top + 30 + (i / StartColumns) * StartCellHeight,
				 cell - 2, StartCellHeight - 4)];
    }
  [self addItem:[NSDictionary dictionaryWithObjectsAndKeys:
      @"power", @"kind", NSLocalizedString(@"Power", nil), @"title", nil]
	   rect:NSMakeRect(StartWidth - StartPad - 36,
			   StartHeight - StartBarHeight + 13, 36, 36)];
  if (_powerOpen)
    {
      /* Above the button, as Windows shows it; drawn last, so on top. */
      NSArray *kinds = [NSArray arrayWithObjects:@"logout", @"restart",
				@"shutdown", nil];
      NSArray *titles = [NSArray arrayWithObjects:
	  [NSString stringWithFormat:NSLocalizedString(@"Log Out %@…", nil),
		    [NSFullUserName() length] ? NSFullUserName() : NSUserName()],
	  NSLocalizedString(@"Restart…", nil), NSLocalizedString(@"Shut Down…", nil), nil];
      CGFloat top = StartHeight - StartBarHeight + 8 - 3 * 32 - 8;
      for (i = 0; i < 3; i++)
	[self addItem:[NSDictionary dictionaryWithObjectsAndKeys:
	    [kinds objectAtIndex:i], @"kind", [titles objectAtIndex:i], @"title",
	    [NSNumber numberWithInt:i == 0 ? 3 : 0], @"box", nil]
		 rect:NSMakeRect(StartWidth - StartPad - 210, top + 4 + i * 32,
				 202, 30)];
    }
  if (_pinFor != nil)
    {
      /* Where the right click was, kept inside the panel. */
      BOOL pinned = [_owner isPinned:[_pinFor objectForKey:@"path"]];
      NSRect r = NSMakeRect(MIN(_pinAt.x, StartWidth - 196), _pinAt.y, 180, 30);

      if (NSMaxY(r) + 32 > StartHeight - 8)
	r.origin.y = StartHeight - 8 - 62;
      [self addItem:[NSDictionary dictionaryWithObjectsAndKeys:
	  pinned ? @"unpin" : @"pin", @"kind",
	  pinned ? NSLocalizedString(@"Unpin from Start", nil) : NSLocalizedString(@"Pin to Start", nil), @"title",
	  [NSNumber numberWithInt:2], @"box", nil]
	       rect:r];
      /* As on Windows 11: an app in Start can go on the taskbar too. */
      [self addItem:[NSDictionary dictionaryWithObjectsAndKeys:
	  @"taskbar", @"kind", NSLocalizedString(@"Pin to taskbar", nil), @"title",
	  [NSNumber numberWithInt:0], @"box", nil]
	       rect:NSOffsetRect(r, 0, 32)];
    }
  [self setNeedsDisplay:YES];
}

- (NSInteger) itemAtPoint: (NSPoint)p
{
  NSInteger i;

  /* The last drawn is on top. */
  for (i = (NSInteger)[_items count] - 1; i >= 0; i--)
    if (NSPointInRect(p, [[[_items objectAtIndex:i] objectForKey:@"rect"]
			    rectValue]))
      return i;
  return -1;
}

- (void) openFirst
{
  if ([_items count] > 0 && _hover >= 0)
    [_owner openItem:[_items objectAtIndex:_hover]];
}

- (void) mouseMoved: (NSEvent *)event
{
  NSInteger i = [self itemAtPoint:[self convertPoint:[event locationInWindow]
					     fromView:nil]];
  if (i != _hover && ([[_owner query] length] == 0 || i >= 0))
    {
      _hover = i;
      [self setNeedsDisplay:YES];
    }
}

- (void) mouseUp: (NSEvent *)event
{
  NSInteger i = [self itemAtPoint:[self convertPoint:[event locationInWindow]
					     fromView:nil]];
  NSDictionary *item;
  NSString *kind;

  item = i >= 0 ? [_items objectAtIndex:i] : nil;
  kind = [item objectForKey:@"kind"];
  if (_pinFor != nil)
    {
      /* Pin or Unpin, or a click elsewhere, closes it. */
      NSString *path = [_pinFor objectForKey:@"path"];
      BOOL chosen = [kind isEqual:@"pin"] || [kind isEqual:@"unpin"];

      AUTORELEASE(RETAIN(path));
      DESTROY(_pinFor);
      if ([kind isEqual:@"taskbar"] && path != nil)
	{
	  /* The same request Workspace's File > Add to Dock makes. */
	  [[NSDistributedNotificationCenter defaultCenter]
	    postNotificationName:@"org.nextbsd.Dock.KeepApplications"
			  object:nil
			userInfo:[NSDictionary dictionaryWithObject:
					[NSArray arrayWithObject:path]
							   forKey:@"paths"]];
	  [self reload];
	  return;
	}
      if (chosen)
	[_owner setApplication:path pinned:[kind isEqual:@"pin"]];
      else
	[self reload];
      return;
    }
  if ([kind isEqual:@"power"] || (_powerOpen && ![kind isEqual:@"logout"]
      && ![kind isEqual:@"restart"] && ![kind isEqual:@"shutdown"]))
    {
      /* The button opens and closes the flyout; a click elsewhere just
	 closes it. */
      _powerOpen = [kind isEqual:@"power"] ? !_powerOpen : NO;
      [self reload];
      return;
    }
  _powerOpen = NO;
  if ([kind isEqual:@"logout"])
    [_owner logOut:nil];
  else if ([kind isEqual:@"restart"])
    [_owner restart:nil];
  else if ([kind isEqual:@"shutdown"])
    [_owner shutDown:nil];
  else if (item != nil)
    [_owner openItem:item];
}

/* A right click on an app: Pin to Start or Unpin from Start. */
- (void) rightMouseDown: (NSEvent *)event
{
  NSPoint p = [self convertPoint:[event locationInWindow] fromView:nil];
  NSInteger i = [self itemAtPoint:p];
  NSDictionary *item = i >= 0 ? [_items objectAtIndex:i] : nil;

  _powerOpen = NO;
  DESTROY(_pinFor);
  if ([[item objectForKey:@"kind"] isEqual:@"app"])
    {
      ASSIGN(_pinFor, item);
      _pinAt = p;
    }
  [self reload];
}

- (void) scrollWheel: (NSEvent *)event
{
  if (![_owner showsAllApps])
    return;
  _scroll = MAX(0, _scroll - [event deltaY] * 20);
  _scroll = MIN(_scroll, MAX(0, [[_owner applications] count] * StartRowHeight
			       - (StartHeight - StartBarHeight - 112)));
  [self reload];
}

- (NSDictionary *) textAttributes: (CGFloat)size weight: (BOOL)bold
			     color: (NSColor *)color
{
  return [NSDictionary dictionaryWithObjectsAndKeys:
      bold ? [NSFont boldSystemFontOfSize:size] : [NSFont systemFontOfSize:size],
      NSFontAttributeName, color, NSForegroundColorAttributeName, nil];
}

- (void) drawIconFor: (NSDictionary *)item in: (NSRect)rect
{
  NSImage *icon;
  NSString *kind = [item objectForKey:@"kind"];

  if ([kind isEqual:@"fileviewer"])
    icon = [NSImage imageNamed:@"common_Folder"];
  else if ([kind isEqual:@"preferences"])
    icon = AUTORELEASE([[NSImage alloc] initWithContentsOfFile:
	     [[NSBundle mainBundle] pathForResource:@"Preferences" ofType:@"png"]]);
  else
    icon = [[NSWorkspace sharedWorkspace] iconForFile:[item objectForKey:@"path"]];
  [icon drawInRect:rect fromRect:NSZeroRect operation:NSCompositeSourceOver
	  fraction:1.0 respectFlipped:YES hints:nil];
}

- (void) drawRect: (NSRect)dirty
{
  NSColor *text = StartColor(0xeef0f4, 0x1d1f24);
  NSColor *dim = StartColor(0x9aa0ac, 0x5f6470);
  NSColor *hover = [StartColor(0xffffff, 0x000000)
		     colorWithAlphaComponent:StartIsLight() ? 0.05 : 0.07];
  NSColor *accent = StartColor(0x00d4ff, 0x00b4dc);
  NSRect bounds = [self bounds];
  NSString *query = [_owner query];
  NSUInteger i;

  [[NSColor clearColor] set];
  NSRectFill(dirty);
  [[StartColor(0x24262d, 0xf6f7f9) colorWithAlphaComponent:0.97] set];
  [[NSBezierPath bezierPathWithRoundedRect:bounds xRadius:12 yRadius:12] fill];
  [[StartColor(0x3a3e48, 0xd3d5db) colorWithAlphaComponent:0.9] set];
  [[NSBezierPath bezierPathWithRoundedRect:NSInsetRect(bounds, 0.5, 0.5)
				    xRadius:12 yRadius:12] stroke];

  /* The search field's box; the text field sits in it. */
  [StartColor(0x15171c, 0xffffff) set];
  [[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(StartPad, 22,
		    StartWidth - 2 * StartPad, 36) xRadius:18 yRadius:18] fill];
  {
    /* A magnifying glass. */
    NSBezierPath *glass = [NSBezierPath bezierPathWithOvalInRect:
				      NSMakeRect(StartPad + 13, 32, 11, 11)];
    [glass moveToPoint:NSMakePoint(StartPad + 22.5, 41.5)];
    [glass lineToPoint:NSMakePoint(StartPad + 27, 46)];
    [glass setLineWidth:1.6];
    [glass setLineCapStyle:NSRoundLineCapStyle];
    [dim set];
    [glass stroke];
  }

  if ([query length] > 0)
    [NSLocalizedString(@"Best matches", nil) drawAtPoint:NSMakePoint(StartPad + 2, 58)
		  withAttributes:[self textAttributes:13 weight:YES color:text]];
  else if ([_owner showsAllApps])
    [NSLocalizedString(@"All apps", nil) drawAtPoint:NSMakePoint(StartPad + 2, 80)
	      withAttributes:[self textAttributes:14 weight:YES color:text]];
  else
    {
      [NSLocalizedString(@"Pinned", nil) drawAtPoint:NSMakePoint(StartPad + 2, 80)
	      withAttributes:[self textAttributes:14 weight:YES color:text]];
    }

  for (i = 0; i < [_items count]; i++)
    {
      NSDictionary *item = [_items objectAtIndex:i];
      NSRect r = [[item objectForKey:@"rect"] rectValue];
      NSString *kind = [item objectForKey:@"kind"];
      NSString *title = [item objectForKey:@"title"];
      BOOL lit = (NSInteger)i == _hover;

      if ([kind isEqual:@"allapps"])
	{
	  [hover set];
	  [[NSBezierPath bezierPathWithRoundedRect:r xRadius:6 yRadius:6] fill];
	  [[title stringByAppendingString:[_owner showsAllApps] ? @"" : @"  ›"]
	      drawAtPoint:NSMakePoint(NSMinX(r) + 10, NSMinY(r) + 4)
	   withAttributes:[self textAttributes:12 weight:NO color:text]];
	  continue;
	}
      if ([kind isEqual:@"power"])
	{
	  if (lit)
	    {
	      [hover set];
	      [[NSBezierPath bezierPathWithRoundedRect:r xRadius:8 yRadius:8] fill];
	    }
	  {
	    /* The power symbol: a ring open at the top, and a bar. */
	    NSPoint c = NSMakePoint(NSMidX(r), NSMidY(r) + 1);
	    NSBezierPath *ring = [NSBezierPath bezierPath];
	    [ring appendBezierPathWithArcWithCenter:c radius:7
				       startAngle:-60 endAngle:240 clockwise:NO];
	    [ring moveToPoint:NSMakePoint(c.x, c.y - 9)];
	    [ring lineToPoint:NSMakePoint(c.x, c.y - 1)];
	    [ring setLineWidth:1.8];
	    [ring setLineCapStyle:NSRoundLineCapStyle];
	    [text set];
	    [ring stroke];
	  }
	  continue;
	}
      if ([kind isEqual:@"logout"] || [kind isEqual:@"restart"]
	  || [kind isEqual:@"shutdown"] || [kind isEqual:@"pin"]
	  || [kind isEqual:@"unpin"] || [kind isEqual:@"taskbar"])
	{
	  int rows = [[item objectForKey:@"box"] intValue];

	  if (rows > 0)
	    {
	      /* The flyout's box, behind its rows. */
	      NSRect box = NSMakeRect(NSMinX(r) - 4, NSMinY(r) - 4,
				      NSWidth(r) + 8, rows * 32 + 4);
	      [StartColor(0x2e3139, 0xffffff) set];
	      [[NSBezierPath bezierPathWithRoundedRect:box xRadius:8
					       yRadius:8] fill];
	      [StartColor(0x454a55, 0xd3d5db) set];
	      [[NSBezierPath bezierPathWithRoundedRect:NSInsetRect(box, 0.5, 0.5)
					       xRadius:8 yRadius:8] stroke];
	    }
	  if (lit)
	    {
	      [hover set];
	      [[NSBezierPath bezierPathWithRoundedRect:r xRadius:5
					       yRadius:5] fill];
	    }
	  [title drawAtPoint:NSMakePoint(NSMinX(r) + 12, NSMinY(r) + 7)
	      withAttributes:[self textAttributes:13 weight:NO color:text]];
	  continue;
	}
      if (lit)
	{
	  [([query length] > 0 ? [accent colorWithAlphaComponent:0.25] : hover) set];
	  [[NSBezierPath bezierPathWithRoundedRect:r xRadius:8 yRadius:8] fill];
	}
      if ([query length] > 0 || [_owner showsAllApps])
	{
	  NSString *where = [kind isEqual:@"app"]
	    ? ([StartSettingsNames() containsObject:title] ? NSLocalizedString(@"Setting", nil) : NSLocalizedString(@"App", nil))
	    : [item objectForKey:@"where"];
	  [self drawIconFor:item in:NSMakeRect(NSMinX(r) + 8, NSMinY(r) + 6, 24, 24)];
	  [title drawAtPoint:NSMakePoint(NSMinX(r) + 42, NSMinY(r) + 10)
	      withAttributes:[self textAttributes:13 weight:NO color:text]];
	  if (where)
	    [where drawAtPoint:NSMakePoint(NSMaxX(r) - 90, NSMinY(r) + 11)
		withAttributes:[self textAttributes:11 weight:NO color:dim]];
	}
      else if ([kind isEqual:@"file"])
	{
	  NSString *folder = [[[item objectForKey:@"path"]
				stringByDeletingLastPathComponent] lastPathComponent];
	  [self drawIconFor:item in:NSMakeRect(NSMinX(r) + 8, NSMinY(r) + 6, 32, 32)];
	  [title drawAtPoint:NSMakePoint(NSMinX(r) + 50, NSMinY(r) + 6)
	      withAttributes:[self textAttributes:13 weight:NO color:text]];
	  [folder drawAtPoint:NSMakePoint(NSMinX(r) + 50, NSMinY(r) + 24)
	       withAttributes:[self textAttributes:11 weight:NO color:dim]];
	}
      else
	{
	  NSDictionary *attrs = [self textAttributes:12 weight:NO color:text];
	  NSSize size = [title sizeWithAttributes:attrs];
	  [self drawIconFor:item in:NSMakeRect(floor(NSMidX(r) - 20), NSMinY(r) + 10,
					       40, 40)];
	  if (size.width > NSWidth(r) - 4)
	    {
	      while ([title length] > 3 && size.width > NSWidth(r) - 10)
		{
		  title = [title substringToIndex:[title length] - 1];
		  size = [[title stringByAppendingString:@"…"] sizeWithAttributes:attrs];
		}
	      title = [title stringByAppendingString:@"…"];
	    }
	  [title drawAtPoint:NSMakePoint(floor(NSMidX(r) - size.width / 2),
					 NSMinY(r) + 58)
	      withAttributes:attrs];
	}
    }

  /* The user, at the bottom. */
  [NSGraphicsContext saveGraphicsState];
  [[NSBezierPath bezierPathWithRoundedRect:NSInsetRect(bounds, 1, 1)
				    xRadius:11 yRadius:11] addClip];
  [[StartColor(0x000000, 0x000000) colorWithAlphaComponent:
      StartIsLight() ? 0.03 : 0.12] set];
  NSRectFillUsingOperation(NSMakeRect(0, StartHeight - StartBarHeight,
				      StartWidth, StartBarHeight),
			   NSCompositeSourceOver);
  [NSGraphicsContext restoreGraphicsState];
  [StartColor(0x6f80e8, 0x6f80e8) set];
  [[NSBezierPath bezierPathWithOvalInRect:
      NSMakeRect(StartPad, StartHeight - StartBarHeight + 15, 32, 32)] fill];
  [[[NSFullUserName() length] ? NSFullUserName() : NSUserName()
      substringToIndex:1]
      drawAtPoint:NSMakePoint(StartPad + 10, StartHeight - StartBarHeight + 21)
   withAttributes:[self textAttributes:14 weight:YES color:[NSColor whiteColor]]];
  [([NSFullUserName() length] ? NSFullUserName() : NSUserName())
      drawAtPoint:NSMakePoint(StartPad + 44, StartHeight - StartBarHeight + 23)
   withAttributes:[self textAttributes:13 weight:NO color:text]];
}

@end
