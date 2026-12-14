local Foundation = require("@rbxpkg/Foundation")
local React = require("@pkg/React")

local FlipbookStoreContext = require("@root/FlipbookStore/FlipbookStoreContext")
local StorybookTreeView = require("@root/Storybook/StorybookTreeView")

local InputSize = Foundation.Enums.InputSize
local ScrollView = Foundation.ScrollView
local SearchInput = Foundation.SearchInput
local View = Foundation.View
local withCommonProps = Foundation.Utility.withCommonProps

local e = React.createElement
local useBinding = React.useBinding
local useCallback = React.useCallback
local useState = React.useState

-- A one-pixel gap is layout rounding, not a list that needs to scroll.
local SCROLL_OVERFLOW_TOLERANCE = 1

type SidebarProps = {
	topbarInset: Rect?,
} & Foundation.CommonProps

local function Sidebar(props: SidebarProps)
	local flipbookStore = FlipbookStoreContext.use()
	local launchData = flipbookStore.getLaunchData()
	local initialSearchTerm = if launchData then launchData.search else nil
	local searchTerm: string?, setSearchTerm = useState(initialSearchTerm)
	local onSearchTermChanged = useCallback(function(newSearchTerm: string)
		setSearchTerm(if newSearchTerm == "" then nil else newSearchTerm)
	end, {})

	-- ScrollBarInset does not shrink these children while the canvas sizes to
	-- them, so the scrollbar is drawn on top of the story buttons. Reserve the
	-- bar's own thickness on the right while the list overflows.
	local scrollBarPadding, setScrollBarPadding = useBinding(0)
	local updateScrollBarPadding = useCallback(function(instance: ScrollingFrame)
		local isOverflowing = instance.AbsoluteCanvasSize.Y > instance.AbsoluteWindowSize.Y + SCROLL_OVERFLOW_TOLERANCE
		setScrollBarPadding(if isOverflowing then instance.ScrollBarThickness else 0)
	end, {})

	return e(
		View,
		withCommonProps(props, {
			tag = "bg-surface-0 col size-full",
			padding = if props.topbarInset
				then {
					top = UDim.new(0, math.max(props.topbarInset.Max.Y, 0)),
				}
				else nil,
		}),
		{
			Search = e(View, {
				LayoutOrder = 1,
				tag = "auto-y padding-medium size-full-0",
			}, {
				SearchBar = e(SearchInput, {
					onChanged = onSearchTermChanged,
					placeholder = "Search...",
					size = InputSize.Small,
					text = searchTerm or "",
					width = UDim.new(1, 0),
				}),
			}),

			Content = e(ScrollView, {
				LayoutOrder = 2,
				onAbsoluteCanvasSizeChanged = updateScrollBarPadding,
				onAbsoluteWindowSizeChanged = updateScrollBarPadding,
				scroll = {
					AutomaticCanvasSize = Enum.AutomaticSize.Y,
					CanvasSize = UDim2.fromScale(0, 0),
					ScrollingDirection = Enum.ScrollingDirection.Y,
				},
				layout = {
					FillDirection = Enum.FillDirection.Vertical,
					-- Fill sizes each row to the padded width, so the story buttons
					-- end where the scrollbar begins.
					HorizontalFlex = Enum.UIFlexAlignment.Fill,
				},
				tag = "shrink size-full",
			}, {
				ScrollPadding = e("UIPadding", {
					PaddingRight = scrollBarPadding:map(function(offset: number)
						return UDim.new(0, offset)
					end),
				}),
				StorybookTreeView = e(StorybookTreeView, {
					searchTerm = searchTerm,
				}),
			}),
		}
	)
end

return React.memo(Sidebar)
