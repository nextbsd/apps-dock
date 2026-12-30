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

#import "SettingsControllerPrivate.h"
#import "DockPreferences.h"
#import "WSDockManager.h"

/*
 * The panel's layout (nextbsd/nextbsd#871), in the sizes the theme draws
 * controls at (nextbsd-theme AppearanceMetrics.h). Each tab is laid out
 * from its top, DSInset from the tab's edges.
 */
#define DSMargin 24.0        /* METRICS_CONTENT_SIDE_MARGIN */
#define DSTabTop 12.0        /* METRICS_SPACE_12: a tab view and the top */
#define DSBottomMargin 20.0  /* METRICS_CONTENT_BOTTOM_MARGIN */
#define DSInset 16.0         /* METRICS_SPACE_16: a box's edge and content */
#define DSLabelGap 8.0       /* METRICS_SPACE_8 */
#define DSStackGap 16.0      /* METRICS_SPACE_16 */
#define DSGroupGap 20.0      /* METRICS_SPACE_20 */
#define DSButtonGap 12.0     /* METRICS_BUTTON_HORIZ_INTERSPACE */
#define DSRowHeight 22.0     /* METRICS_TEXT_INPUT_FIELD_HEIGHT */
#define DSButtonHeight 20.0  /* METRICS_BUTTON_HEIGHT */
#define DSButtonWidth 100.0  /* METRICS_BUTTON_MIN_WIDTH */
#define DSCheckHeight 18.0   /* METRICS_RADIO_BUTTON_SIZE */
#define DSCheckSpacing 20.0  /* METRICS_RADIO_BUTTON_LINE_SPACING */
#define DSLabelWidth 110.0
#define DSWideLabelWidth 130.0
#define DSControlX (DSInset + DSLabelWidth + DSLabelGap)
#define DSWideControlX (DSInset + DSWideLabelWidth + DSLabelGap)
/* Wide enough for Apply, Move Up and Move Down after the labels. */
#define DSPanelWidth 526.0
#define DSTabHeight 448.0
#define DSPanelHeight (DSTabTop + DSTabHeight + DSGroupGap + DSButtonHeight \
		       + DSBottomMargin)
/* The tab's content: GSTheme takes the tabs (METRICS_TAB_HEIGHT) and a
   border off the tab view; the views follow the top if it differs. */
#define DSTabContentWidth (DSPanelWidth - 2 * DSMargin - 3)
#define DSTabContentHeight (DSTabHeight - 30 - 2)

/* A frame in a tab, given by its distance from the tab's top. */
static NSRect
DSRect(CGFloat x, CGFloat top, CGFloat width, CGFloat height)
{
  return NSMakeRect(x, DSTabContentHeight - top - height, width, height);
}

/* Keep a tab's controls at its top when the tab view resizes it. */
static void
DSPinToTop(NSView *view)
{
  NSUInteger i;

  for (i = 0; i < [[view subviews] count]; i++)
    {
      [[[view subviews] objectAtIndex:i] setAutoresizingMask:NSViewMinYMargin];
    }
}

@implementation SettingsController (Panel)

- (NSTextField *) valueLabelWithFrame: (NSRect)frame
{
  NSTextField *label = [[NSTextField alloc] initWithFrame:frame];

  [label setEditable:NO];
  [label setSelectable:NO];
  [label setBordered:NO];
  [label setBezeled:NO];
  [label setDrawsBackground:NO];
  [label setAlignment:NSRightTextAlignment];
  [label setFont:[NSFont systemFontOfSize:[NSFont systemFontSize]]];
  return label;
}


- (NSTextField *) labelWithTitle: (NSString *)title frame: (NSRect)frame
{
  NSTextField *label = AUTORELEASE([[NSTextField alloc] initWithFrame:frame]);

  [label setStringValue:title];
  [label setEditable:NO];
  [label setSelectable:NO];
  [label setBordered:NO];
  [label setBezeled:NO];
  [label setDrawsBackground:NO];
  [label setFont:[NSFont boldSystemFontOfSize:[NSFont systemFontSize]]];
  return label;
}


- (NSButton *) buttonWithTitle: (NSString *)title
			 frame: (NSRect)frame
		    buttonType: (NSButtonType)buttonType
			action: (SEL)action
{
  NSButton *button = [[NSButton alloc] initWithFrame:frame];

  [button setTitle:title];
  [button setButtonType:buttonType];
  [button setTarget:self];
  [button setAction:action];
  return button;
}


- (void) createPanel
{
  NSView *contentView;
  NSView *dockView;
  NSView *appearanceView;
  NSView *behaviorView;
  NSView *applicationsView;
  NSTabView *tabView;
  NSTabViewItem *tabItem;
  NSTextField *label;
  NSButton *closeButton;
  NSColorPanel *colorPanel;
  NSArray *placements;
  NSUInteger i;
  CGFloat top;
  CGFloat x;

  if (_panel)
    {
      return;
    }

  _panel = [[NSPanel alloc]
	     initWithContentRect:NSMakeRect(0, 0, DSPanelWidth, DSPanelHeight)
		       styleMask:NSTitledWindowMask | NSClosableWindowMask
			 backing:NSBackingStoreBuffered
			   defer:NO];
  [_panel setTitle:NSLocalizedString(@"Dock Settings", nil)];
  [_panel setReleasedWhenClosed:NO];
  [_panel setDelegate:self];

  contentView = [_panel contentView];

  tabView = AUTORELEASE([[NSTabView alloc]
			  initWithFrame:NSMakeRect(DSMargin,
						   DSPanelHeight - DSTabTop
						   - DSTabHeight,
						   DSPanelWidth - 2 * DSMargin,
						   DSTabHeight)]);
  [contentView addSubview:tabView];

  dockView = AUTORELEASE([[NSView alloc]
			   initWithFrame:NSMakeRect(0, 0, DSTabContentWidth,
						    DSTabContentHeight)]);
  tabItem = AUTORELEASE([[NSTabViewItem alloc] initWithIdentifier:@"Dock"]);
  [tabItem setLabel:NSLocalizedString(@"Dock", nil)];
  [tabItem setView:dockView];
  [tabView addTabViewItem:tabItem];

  appearanceView = AUTORELEASE([[NSView alloc]
				 initWithFrame:NSMakeRect(0, 0, DSTabContentWidth,
							  DSTabContentHeight)]);
  tabItem = AUTORELEASE([[NSTabViewItem alloc] initWithIdentifier:@"Appearance"]);
  [tabItem setLabel:NSLocalizedString(@"Appearance", nil)];
  [tabItem setView:appearanceView];
  [tabView addTabViewItem:tabItem];

  behaviorView = AUTORELEASE([[NSView alloc]
			       initWithFrame:NSMakeRect(0, 0, DSTabContentWidth,
							DSTabContentHeight)]);
  tabItem = AUTORELEASE([[NSTabViewItem alloc] initWithIdentifier:@"Behavior"]);
  [tabItem setLabel:NSLocalizedString(@"Behavior", nil)];
  [tabItem setView:behaviorView];
  [tabView addTabViewItem:tabItem];

  applicationsView = AUTORELEASE([[NSView alloc]
				   initWithFrame:NSMakeRect(0, 0, DSTabContentWidth,
							    DSTabContentHeight)]);
  tabItem = AUTORELEASE([[NSTabViewItem alloc] initWithIdentifier:@"Applications"]);
  [tabItem setLabel:NSLocalizedString(@"Applications", nil)];
  [tabItem setView:applicationsView];
  [tabView addTabViewItem:tabItem];

  [self addExtrasTabToTabView:tabView];

  /* Dock. */
  top = DSInset;
  label = [self labelWithTitle:NSLocalizedString(@"Placement", nil)
			 frame:DSRect(DSInset, top, DSLabelWidth, DSRowHeight)];
  [dockView addSubview:label];

  _placementPopup =
    [[NSPopUpButton alloc] initWithFrame:DSRect(DSControlX, top, 170,
						DSRowHeight)
			       pullsDown:NO];
  if ([WSDockManager isWindowServerSession])
    {
      /* On WindowServer the Dock fills a whole screen edge; each edge
       * is saved as the DockPlacement that stands for it. */
      placements = [NSArray arrayWithObjects:
			      NSLocalizedString(@"Left", nil), NSLocalizedString(@"Right", nil), NSLocalizedString(@"Top", nil), NSLocalizedString(@"Bottom", nil), nil];
      for (i = 0; i < [placements count]; i++)
	{
	  [_placementPopup addItemWithTitle:[placements objectAtIndex:i]];
	  [[_placementPopup itemAtIndex:i] setTag:
	     (NSInteger)[DockPreferences placementForEdge:(DockEdge)i]];
	}
    }
  else
    {
      placements = [NSArray arrayWithObjects:
			      NSLocalizedString(@"Left Top", nil),
			    NSLocalizedString(@"Left Center", nil),
			    NSLocalizedString(@"Right Top", nil),
			    NSLocalizedString(@"Right Center", nil),
			    NSLocalizedString(@"Top Center", nil),
			    NSLocalizedString(@"Bottom Center", nil),
			    nil];
      for (i = 0; i < [placements count]; i++)
	{
	  [_placementPopup addItemWithTitle:[placements objectAtIndex:i]];
	  [[_placementPopup itemAtIndex:i] setTag:(NSInteger)i];
	}
    }
  [_placementPopup setTarget:self];
  [_placementPopup setAction:@selector(placementChanged:)];
  [dockView addSubview:_placementPopup];
  top += DSRowHeight + DSStackGap;

  /* Where the Dock sits along that edge, its position on screen, on
   * WindowServer only (X11's placements say it themselves). */
  if ([WSDockManager isWindowServerSession])
    {
      label = [self labelWithTitle:NSLocalizedString(@"Alignment", nil)
			     frame:DSRect(DSInset, top, DSLabelWidth,
					  DSRowHeight)];
      [dockView addSubview:label];
      _alignmentPopup =
	[[NSPopUpButton alloc] initWithFrame:DSRect(DSControlX, top, 170,
						    DSRowHeight)
				   pullsDown:NO];
      [_alignmentPopup addItemWithTitle:NSLocalizedString(@"Centered", nil)];
      [[_alignmentPopup itemAtIndex:0] setTag:DockAlignmentCenter];
      [_alignmentPopup addItemWithTitle:NSLocalizedString(@"Start of Edge", nil)];
      [[_alignmentPopup itemAtIndex:1] setTag:DockAlignmentStart];
      [_alignmentPopup setTarget:self];
      [_alignmentPopup setAction:@selector(alignmentChanged:)];
      [dockView addSubview:_alignmentPopup];
      top += DSRowHeight + DSStackGap;
    }

  /* A label beside radio buttons: the first one centred on the label. */
  label = [self labelWithTitle:NSLocalizedString(@"Icon Cells", nil)
			 frame:DSRect(DSInset, top, DSLabelWidth, DSRowHeight)];
  [dockView addSubview:label];

  _cellSize64Button =
    [self buttonWithTitle:@"64 x 64"
		    frame:DSRect(DSControlX, top + 2, 160, DSCheckHeight)
	       buttonType:NSRadioButton
		   action:@selector(dockCellSizeChanged:)];
  [_cellSize64Button setTag:SettingsDockCellSizeMode64];
  [dockView addSubview:_cellSize64Button];

  _currentCellSizeButton =
    [self buttonWithTitle:[_delegate settingsControllerCurrentDockCellSizeTitle:self]
		    frame:DSRect(DSControlX, top + 2 + DSCheckSpacing, 160,
				 DSCheckHeight)
	       buttonType:NSRadioButton
		   action:@selector(dockCellSizeChanged:)];
  [_currentCellSizeButton setTag:SettingsDockCellSizeModeCurrent];
  [dockView addSubview:_currentCellSizeButton];
  top += 2 + DSCheckSpacing + DSCheckHeight + DSStackGap;

  label = [self labelWithTitle:NSLocalizedString(@"State Dots", nil)
			 frame:DSRect(DSInset, top, DSLabelWidth, DSRowHeight)];
  [dockView addSubview:label];

  _runningDotButton =
    [self buttonWithTitle:NSLocalizedString(@"Dot when running", nil)
		    frame:DSRect(DSControlX, top + 2, 170, DSCheckHeight)
	       buttonType:NSRadioButton
		   action:@selector(runningIndicatorModeChanged:)];
  [_runningDotButton setTag:DockRunningIndicatorModeRunningDot];
  [dockView addSubview:_runningDotButton];

  _notRunningDotsButton =
    [self buttonWithTitle:NSLocalizedString(@"Dots when stopped", nil)
		    frame:DSRect(DSControlX, top + 2 + DSCheckSpacing, 170,
				 DSCheckHeight)
	       buttonType:NSRadioButton
		   action:@selector(runningIndicatorModeChanged:)];
  [_notRunningDotsButton setTag:DockRunningIndicatorModeNotRunningDots];
  [dockView addSubview:_notRunningDotsButton];
  top += 2 + DSCheckSpacing + DSCheckHeight + DSStackGap;

  label = [self labelWithTitle:NSLocalizedString(@"Size", nil)
			 frame:DSRect(DSInset, top, DSLabelWidth, DSRowHeight)];
  [dockView addSubview:label];

  _dockScaleSlider =
    [[NSSlider alloc] initWithFrame:DSRect(DSControlX, top, 220, DSRowHeight)];
  [_dockScaleSlider setMinValue:0.5];
  [_dockScaleSlider setMaxValue:1.5];
  [_dockScaleSlider setContinuous:YES];
  [_dockScaleSlider setTarget:self];
  [_dockScaleSlider setAction:@selector(dockScaleChanged:)];
  [dockView addSubview:_dockScaleSlider];
  _dockScaleValueLabel =
    [self valueLabelWithFrame:DSRect(DSControlX + 220 + DSLabelGap, top, 54,
				     DSRowHeight)];
  [dockView addSubview:_dockScaleValueLabel];
  top += DSRowHeight + DSGroupGap;

  _allowsGapsButton =
    [self buttonWithTitle:NSLocalizedString(@"Allow gaps (NeXT style)", nil)
                    frame:DSRect(DSInset, top, 300, DSCheckHeight)
               buttonType:NSSwitchButton action:@selector(allowsGapsChanged:)];
  [dockView addSubview:_allowsGapsButton];
  DSPinToTop(dockView);

  /* Appearance. */
  top = DSInset;
  label = [self labelWithTitle:NSLocalizedString(@"Color", nil)
			 frame:DSRect(DSInset, top + 5, DSLabelWidth,
				      DSRowHeight)];
  [appearanceView addSubview:label];

  _backgroundColorWell =
    [[NSColorWell alloc] initWithFrame:DSRect(DSWideControlX, top, 58, 32)];
  [_backgroundColorWell setTarget:self];
  [_backgroundColorWell setAction:@selector(backgroundColorChanged:)];
  [appearanceView addSubview:_backgroundColorWell];
  colorPanel = [NSColorPanel sharedColorPanel];
  [colorPanel setShowsAlpha:NO];
  [colorPanel setContinuous:YES];
  top += 32 + DSStackGap;

  _transparencyLabel =
    [self labelWithTitle:NSLocalizedString(@"Transparency", nil)
		   frame:DSRect(DSInset, top, DSWideLabelWidth, DSRowHeight)];
  RETAIN(_transparencyLabel);
  [appearanceView addSubview:_transparencyLabel];

  _transparencySlider =
    [[NSSlider alloc] initWithFrame:DSRect(DSWideControlX, top, 220,
					   DSRowHeight)];
  [_transparencySlider setMinValue:0.0];
  [_transparencySlider setMaxValue:1.0];
  [_transparencySlider setContinuous:YES];
  [_transparencySlider setTarget:self];
  [_transparencySlider setAction:@selector(transparencyChanged:)];
  [appearanceView addSubview:_transparencySlider];
  _transparencyValueLabel =
    [self valueLabelWithFrame:DSRect(DSWideControlX + 220 + DSLabelGap, top,
				     54, DSRowHeight)];
  [appearanceView addSubview:_transparencyValueLabel];
  top += DSRowHeight + DSGroupGap;

  _useCellTileButton =
    [self buttonWithTitle:NSLocalizedString(@"Use common_Tile", nil)
		    frame:DSRect(DSInset, top, 170, DSCheckHeight)
	       buttonType:NSSwitchButton
		   action:@selector(useCellTileChanged:)];
  [appearanceView addSubview:_useCellTileButton];
  top += DSCheckSpacing;

  _showBorderButton =
    [self buttonWithTitle:NSLocalizedString(@"Show Border", nil)
		    frame:DSRect(DSInset, top, 140, DSCheckHeight)
	       buttonType:NSSwitchButton
		   action:@selector(showBorderChanged:)];
  [appearanceView addSubview:_showBorderButton];
  top += DSCheckHeight + DSGroupGap;

  _magnifyHoveredIconsButton =
    [self buttonWithTitle:NSLocalizedString(@"Magnify Icons", nil)
		    frame:DSRect(DSInset, top, 160, DSCheckHeight)
	       buttonType:NSSwitchButton
		   action:@selector(magnifyHoveredIconsChanged:)];
  [appearanceView addSubview:_magnifyHoveredIconsButton];
  top += DSCheckHeight + DSStackGap;

  _hoverIconScaleLabel =
    [self labelWithTitle:NSLocalizedString(@"Hover Size", nil)
		   frame:DSRect(DSInset, top, DSWideLabelWidth, DSRowHeight)];
  RETAIN(_hoverIconScaleLabel);
  [appearanceView addSubview:_hoverIconScaleLabel];

  _hoverIconScaleSlider =
    [[NSSlider alloc] initWithFrame:DSRect(DSWideControlX, top, 220,
					   DSRowHeight)];
  [_hoverIconScaleSlider setMinValue:1.0];
  [_hoverIconScaleSlider setMaxValue:1.5];
  [_hoverIconScaleSlider setContinuous:YES];
  [_hoverIconScaleSlider setTarget:self];
  [_hoverIconScaleSlider setAction:@selector(hoverIconScaleChanged:)];
  [appearanceView addSubview:_hoverIconScaleSlider];
  _hoverIconScaleValueLabel =
    [self valueLabelWithFrame:DSRect(DSWideControlX + 220 + DSLabelGap, top,
				     54, DSRowHeight)];
  [appearanceView addSubview:_hoverIconScaleValueLabel];
  top += DSRowHeight + DSGroupGap;

  label = [self labelWithTitle:NSLocalizedString(@"App Name Delay", nil)
                         frame:DSRect(DSInset, top, DSWideLabelWidth,
				      DSRowHeight)];
  [appearanceView addSubview:label];
  _tooltipDelaySlider =
    [[NSSlider alloc] initWithFrame:DSRect(DSWideControlX, top, 190,
					   DSRowHeight)];
  [_tooltipDelaySlider setMinValue:0.0];
  [_tooltipDelaySlider setMaxValue:2.0];
  [_tooltipDelaySlider setContinuous:YES];
  [_tooltipDelaySlider setTarget:self];
  [_tooltipDelaySlider setAction:@selector(tooltipDelayChanged:)];
  [appearanceView addSubview:_tooltipDelaySlider];
  _tooltipDelayValueLabel =
    [self valueLabelWithFrame:DSRect(DSWideControlX + 190 + DSLabelGap, top,
				     66, DSRowHeight)];
  [appearanceView addSubview:_tooltipDelayValueLabel];
  DSPinToTop(appearanceView);

  /* Behavior: the three bounces together, then one switch to a group. */
  top = DSInset;
  _wiggleOnLaunchButton =
    [self buttonWithTitle:NSLocalizedString(@"Bounce On Launch", nil)
		    frame:DSRect(DSInset, top, 180, DSCheckHeight)
	       buttonType:NSSwitchButton
		   action:@selector(wiggleOnLaunchChanged:)];
  [behaviorView addSubview:_wiggleOnLaunchButton];
  top += DSCheckSpacing;

  _wiggleOnActivationButton =
    [self buttonWithTitle:NSLocalizedString(@"Bounce On Activate", nil)
		    frame:DSRect(DSInset, top, 180, DSCheckHeight)
	       buttonType:NSSwitchButton
		   action:@selector(wiggleOnActivationChanged:)];
  [behaviorView addSubview:_wiggleOnActivationButton];
  top += DSCheckSpacing;

  _wiggleOnAttentionRequestButton =
    [self buttonWithTitle:NSLocalizedString(@"Bounce On Attention", nil)
		    frame:DSRect(DSInset, top, 200, DSCheckHeight)
	       buttonType:NSSwitchButton
		   action:@selector(wiggleOnAttentionRequestChanged:)];
  [behaviorView addSubview:_wiggleOnAttentionRequestButton];
  top += DSCheckHeight + DSGroupGap;

  _playSoundOnRemoveButton =
    [self buttonWithTitle:NSLocalizedString(@"Sound On Remove", nil)
		    frame:DSRect(DSInset, top, 200, DSCheckHeight)
	       buttonType:NSSwitchButton
		   action:@selector(playSoundOnRemoveChanged:)];
  [behaviorView addSubview:_playSoundOnRemoveButton];
  top += DSCheckHeight + DSGroupGap;

  _singleClickLaunchButton =
    [self buttonWithTitle:NSLocalizedString(@"Single Click To Launch", nil)
		    frame:DSRect(DSInset, top, 220, DSCheckHeight)
	       buttonType:NSSwitchButton
		   action:@selector(singleClickLaunchChanged:)];
  [behaviorView addSubview:_singleClickLaunchButton];
  top += DSCheckHeight + DSGroupGap;

  _hideMiniwindowsButton =
    [self buttonWithTitle:NSLocalizedString(@"Hide Miniwindows", nil)
		    frame:DSRect(DSInset, top, 220, DSCheckHeight)
	       buttonType:NSSwitchButton
		   action:@selector(hideMiniwindowsChanged:)];
  [behaviorView addSubview:_hideMiniwindowsButton];
  top += DSCheckHeight + DSGroupGap;

  _keepMissingApplicationsButton =
    [self buttonWithTitle:NSLocalizedString(@"Keep placeholders for missing applications", nil)
                    frame:DSRect(DSInset, top, 390, DSCheckHeight)
               buttonType:NSSwitchButton
                   action:@selector(keepMissingApplicationsChanged:)];
  [behaviorView addSubview:_keepMissingApplicationsButton];
  top += DSCheckHeight + DSGroupGap;

  _useIconManagerButton =
    [self buttonWithTitle:NSLocalizedString(@"Use icon manager for all applications", nil)
                    frame:DSRect(DSInset, top, 390, DSCheckHeight)
                   buttonType:NSSwitchButton
                   action:@selector(useIconManagerChanged:)];
  [_useIconManagerButton setToolTip:
    NSLocalizedString(@"Global default; application overrides take priority. Restart applications after changing this setting.", nil)];
  [behaviorView addSubview:_useIconManagerButton];
  DSPinToTop(behaviorView);

  /* Applications. */
  top = DSInset;
  label = [self labelWithTitle:NSLocalizedString(@"App", nil)
			 frame:DSRect(DSInset, top, DSLabelWidth, DSRowHeight)];
  [applicationsView addSubview:label];

  _applicationPopup =
    [[NSPopUpButton alloc] initWithFrame:DSRect(DSControlX, top, 280,
						DSRowHeight)
			       pullsDown:NO];
  [_applicationPopup setTarget:self];
  [_applicationPopup setAction:@selector(applicationSelectionChanged:)];
  [applicationsView addSubview:_applicationPopup];
  top += DSRowHeight + DSStackGap;

  label = [self labelWithTitle:NSLocalizedString(@"Path", nil)
			 frame:DSRect(DSInset, top, DSLabelWidth, DSRowHeight)];
  [applicationsView addSubview:label];

  _applicationPathField =
    [[NSTextField alloc] initWithFrame:DSRect(DSControlX, top, 280,
					      DSRowHeight)];
  [_applicationPathField setEditable:NO];
  [_applicationPathField setSelectable:YES];
  [_applicationPathField setBordered:NO];
  [_applicationPathField setBezeled:NO];
  [_applicationPathField setDrawsBackground:NO];
  [applicationsView addSubview:_applicationPathField];
  top += DSRowHeight + DSStackGap;

  label = [self labelWithTitle:NSLocalizedString(@"Arguments", nil)
			 frame:DSRect(DSInset, top, DSLabelWidth, DSRowHeight)];
  [applicationsView addSubview:label];

  _applicationArgumentsField =
    [[NSTextField alloc] initWithFrame:DSRect(DSControlX, top, 280,
					      DSRowHeight)];
  [_applicationArgumentsField setTarget:self];
  [_applicationArgumentsField setAction:@selector(applyApplicationArguments:)];
  [applicationsView addSubview:_applicationArgumentsField];
  top += DSRowHeight + DSStackGap;

  x = DSControlX;
  _applyApplicationButton =
    [self buttonWithTitle:NSLocalizedString(@"Apply", nil)
		    frame:DSRect(x, top, DSButtonWidth, DSButtonHeight)
	       buttonType:NSMomentaryPushInButton
		   action:@selector(applyApplicationArguments:)];
  [_applyApplicationButton setBezelStyle:NSRoundedBezelStyle];
  [applicationsView addSubview:_applyApplicationButton];
  x += DSButtonWidth + DSButtonGap;

  _moveApplicationUpButton =
    [self buttonWithTitle:NSLocalizedString(@"Move Up", nil)
		    frame:DSRect(x, top, DSButtonWidth, DSButtonHeight)
	       buttonType:NSMomentaryPushInButton
		   action:@selector(moveApplicationUp:)];
  [_moveApplicationUpButton setBezelStyle:NSRoundedBezelStyle];
  [applicationsView addSubview:_moveApplicationUpButton];
  x += DSButtonWidth + DSButtonGap;

  _moveApplicationDownButton =
    [self buttonWithTitle:NSLocalizedString(@"Move Down", nil)
		    frame:DSRect(x, top, DSButtonWidth, DSButtonHeight)
	       buttonType:NSMomentaryPushInButton
		   action:@selector(moveApplicationDown:)];
  [_moveApplicationDownButton setBezelStyle:NSRoundedBezelStyle];
  [applicationsView addSubview:_moveApplicationDownButton];
  top += DSButtonHeight + DSStackGap;

  _openAtLoginButton =
    [self buttonWithTitle:NSLocalizedString(@"Open At Login", nil)
		    frame:DSRect(DSControlX, top, 160, DSCheckHeight)
	       buttonType:NSSwitchButton
		   action:@selector(openAtLoginChanged:)];
  [applicationsView addSubview:_openAtLoginButton];
  top += DSCheckHeight + DSStackGap;

  /* Delete, and Empty Recycler or Gap before app in one place: the
     Recycler has the one, an app the other. */
  x = DSControlX;
  _deleteApplicationButton =
    [self buttonWithTitle:NSLocalizedString(@"Delete", nil)
		    frame:DSRect(x, top, DSButtonWidth, DSButtonHeight)
	       buttonType:NSMomentaryPushInButton
		   action:@selector(deleteApplication:)];
  [_deleteApplicationButton setBezelStyle:NSRoundedBezelStyle];
  [applicationsView addSubview:_deleteApplicationButton];
  x += DSButtonWidth + DSButtonGap;

  _gapBeforeButton =
    [self buttonWithTitle:NSLocalizedString(@"Gap before app", nil)
                    frame:DSRect(x, top + 1, 196, DSCheckHeight)
               buttonType:NSSwitchButton action:@selector(gapBeforeChanged:)];
  [_gapBeforeButton setToolTip:NSLocalizedString(@"Leave an empty slot before this pinned app. Enable Allow gaps in Dock settings.", nil)];
  [applicationsView addSubview:_gapBeforeButton];

  _emptyRecyclerButton =
    [self buttonWithTitle:NSLocalizedString(@"Empty Recycler", nil)
		    frame:DSRect(x, top, 120, DSButtonHeight)
	       buttonType:NSMomentaryPushInButton
		   action:@selector(emptyRecycler:)];
  [_emptyRecyclerButton setBezelStyle:NSRoundedBezelStyle];
  [applicationsView addSubview:_emptyRecyclerButton];
  top += DSButtonHeight + DSGroupGap;

  label = [self labelWithTitle:NSLocalizedString(@"App Behavior", nil)
			 frame:DSRect(DSInset, top - 2, DSLabelWidth,
				      DSRowHeight)];
  [applicationsView addSubview:label];

  _useDockBehaviorDefaultsButton =
    [self buttonWithTitle:NSLocalizedString(@"Use Dock Defaults", nil)
		    frame:DSRect(DSControlX, top, 180, DSCheckHeight)
	       buttonType:NSSwitchButton
		   action:@selector(useDockBehaviorDefaultsChanged:)];
  [applicationsView addSubview:_useDockBehaviorDefaultsButton];
  top += DSCheckSpacing;

  _applicationWiggleOnLaunchButton =
    [self buttonWithTitle:NSLocalizedString(@"Bounce On Launch", nil)
		    frame:DSRect(DSControlX, top, 180, DSCheckHeight)
	       buttonType:NSSwitchButton
		   action:@selector(applicationWiggleOnLaunchChanged:)];
  [applicationsView addSubview:_applicationWiggleOnLaunchButton];
  top += DSCheckSpacing;

  _applicationWiggleOnActivationButton =
    [self buttonWithTitle:NSLocalizedString(@"Bounce On Activate", nil)
		    frame:DSRect(DSControlX, top, 180, DSCheckHeight)
	       buttonType:NSSwitchButton
		   action:@selector(applicationWiggleOnActivationChanged:)];
  [applicationsView addSubview:_applicationWiggleOnActivationButton];
  top += DSCheckSpacing;

  _applicationWiggleOnAttentionRequestButton =
    [self buttonWithTitle:NSLocalizedString(@"Bounce On Attention", nil)
		    frame:DSRect(DSControlX, top, 190, DSCheckHeight)
	       buttonType:NSSwitchButton
		   action:@selector(applicationWiggleOnAttentionRequestChanged:)];
  [applicationsView addSubview:_applicationWiggleOnAttentionRequestButton];
  top += DSCheckHeight + DSGroupGap;

  label = [self labelWithTitle:NSLocalizedString(@"Icon manager", nil)
                       frame:DSRect(DSInset, top, DSLabelWidth, DSRowHeight)];
  [applicationsView addSubview:label];
  _applicationIconManagerPopup = [[NSPopUpButton alloc]
    initWithFrame:DSRect(DSControlX, top, 280, DSRowHeight) pullsDown:NO];
  [_applicationIconManagerPopup addItemsWithTitles:
    [NSArray arrayWithObjects:NSLocalizedString(@"Use global setting", nil), NSLocalizedString(@"On", nil), NSLocalizedString(@"Off", nil), nil]];
  [_applicationIconManagerPopup setTarget:self];
  [_applicationIconManagerPopup setAction:@selector(applicationIconManagerChanged:)];
  [applicationsView addSubview:_applicationIconManagerPopup];
  top += DSRowHeight + DSLabelGap;
  label = [self labelWithTitle:NSLocalizedString(@"Restart the application to apply icon manager changes.", nil)
                       frame:DSRect(DSInset, top,
				    DSTabContentWidth - 2 * DSInset,
				    DSRowHeight)];
  [applicationsView addSubview:label];
  DSPinToTop(applicationsView);

  /* Close: the default place for a window's button. */
  closeButton = [self buttonWithTitle:NSLocalizedString(@"Close", nil)
				frame:NSMakeRect(DSPanelWidth - DSMargin
						 - DSButtonWidth,
						 DSBottomMargin,
						 DSButtonWidth, DSButtonHeight)
			   buttonType:NSMomentaryPushInButton
			       action:@selector(closePanel:)];
  [closeButton setBezelStyle:NSRoundedBezelStyle];
  [contentView addSubview:closeButton];
  DESTROY(closeButton);

  [self updateControls];
}


/*
 * Extras: a switch per Dock extra to show or hide it, in the status
 * area's order. Only where the Dock has extras (NextBSD's WindowServer).
 */
- (void) addExtrasTabToTabView: (NSTabView *)tabView
{
  NSArray *extras = [_delegate settingsControllerDockExtras:self];
  NSView *extrasView;
  NSTabViewItem *tabItem;
  NSTextField *label;
  NSUInteger i;
  CGFloat top;

  if (![extras count])
    {
      return;
    }
  extrasView = AUTORELEASE([[NSView alloc]
			     initWithFrame:NSMakeRect(0, 0, DSTabContentWidth,
						      DSTabContentHeight)]);
  tabItem = AUTORELEASE([[NSTabViewItem alloc] initWithIdentifier:@"Extras"]);
  [tabItem setLabel:NSLocalizedString(@"Extras", nil)];
  [tabItem setView:extrasView];
  [tabView addTabViewItem:tabItem];

  top = DSInset;
  label = [self labelWithTitle:NSLocalizedString(@"Show in the Dock", nil)
			 frame:DSRect(DSInset, top, 380, DSRowHeight)];
  [extrasView addSubview:label];
  top += DSRowHeight + DSLabelGap;
  _extraButtons = [NSMutableArray new];
  _extraIdentifiers = [NSMutableArray new];
  for (i = 0; i < [extras count]; i++)
    {
      NSDictionary *extra = [extras objectAtIndex:i];
      NSButton *button =
	[self buttonWithTitle:[extra objectForKey:@"name"]
			frame:DSRect(DSInset + DSInset, top, 360,
				     DSCheckHeight)
		   buttonType:NSSwitchButton
		       action:@selector(extraShownChanged:)];

      [button setTag:(NSInteger)i];
      [extrasView addSubview:button];
      [_extraButtons addObject:button];
      [_extraIdentifiers addObject:[extra objectForKey:@"identifier"]];
      RELEASE(button);
      top += (i + 1 < [extras count]) ? DSCheckSpacing : DSCheckHeight;
    }
  top += DSStackGap;
  label = [self labelWithTitle:
		  NSLocalizedString(@"Drag an extra in the Dock to move it. An extra with "
		@"nothing to show (no WLAN, battery or sound) has no tile.", nil)
			 frame:DSRect(DSInset, top,
				      DSTabContentWidth - 2 * DSInset, 40)];
  [label setFont:[NSFont systemFontOfSize:[NSFont smallSystemFontSize]]];
  [extrasView addSubview:label];
  DSPinToTop(extrasView);
}


@end
