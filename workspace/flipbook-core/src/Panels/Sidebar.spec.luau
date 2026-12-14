local CoreGui = game:GetService("CoreGui")

local JestGlobals = require("@pkg/JestGlobals")
local React = require("@pkg/React")
local ReactRoblox = require("@pkg/ReactRoblox")

local ContextProviders = require("@root/Common/ContextProviders")
local MockPlugin = require("@root/Testing/MockPlugin")
local Sidebar = require("./Sidebar")

local act = ReactRoblox.act
local afterEach = JestGlobals.afterEach
local beforeEach = JestGlobals.beforeEach
local expect = JestGlobals.expect
local test = JestGlobals.test

local TEST_ID = "sidebar-spec"

local container: Folder
local root: ReactRoblox.RootType

beforeEach(function()
	container = Instance.new("Folder")
	container.Parent = CoreGui
	root = ReactRoblox.createRoot(container)
end)

afterEach(function()
	act(function()
		root:unmount()
	end)
	container:Destroy()
end)

local function renderTopPadding(topbarInset: Rect?): number
	act(function()
		root:render(React.createElement(ContextProviders, {
			plugin = MockPlugin.new(),
		}, {
			Sidebar = React.createElement(Sidebar, {
				topbarInset = topbarInset,
				testId = TEST_ID,
			}),
		}))
	end)

	for _, descendant in container:GetDescendants() do
		if descendant:IsA("GuiObject") and descendant:HasTag(`data-testid={TEST_ID}`) then
			local padding = descendant:FindFirstChildWhichIsA("UIPadding")
			return if padding then padding.PaddingTop.Offset else 0
		end
	end

	error("Sidebar did not render")
end

local function renderStoryList(): (ScrollingFrame, UIPadding)
	act(function()
		root:render(React.createElement(ContextProviders, {
			plugin = MockPlugin.new(),
		}, {
			Sidebar = React.createElement(Sidebar, {
				testId = TEST_ID,
			}),
		}))
	end)

	local scrollingFrame: ScrollingFrame? = nil
	for _, descendant in container:GetDescendants() do
		if descendant:IsA("ScrollingFrame") and descendant.ScrollingDirection == Enum.ScrollingDirection.Y then
			scrollingFrame = descendant
			break
		end
	end

	if scrollingFrame == nil then
		error("Sidebar did not render a story list")
	end

	local padding = scrollingFrame:FindFirstChildWhichIsA("UIPadding")
	if padding == nil then
		error("Story list has no scrollbar padding")
	end

	return scrollingFrame, padding
end

-- Roblox lays out GUI between frames, and AbsoluteCanvasSize changes are deferred.
local function waitFor(condition: () -> boolean)
	local deadline = os.clock() + 2
	while not condition() and os.clock() < deadline do
		task.wait()
	end
end

local function showStoryList(scrollingFrame: ScrollingFrame, windowHeight: number, canvasHeight: number)
	act(function()
		scrollingFrame.AutomaticCanvasSize = Enum.AutomaticSize.None
		scrollingFrame.Size = UDim2.fromOffset(220, windowHeight)
		scrollingFrame.CanvasSize = UDim2.fromOffset(220, canvasHeight)
		waitFor(function()
			return scrollingFrame.AbsoluteCanvasSize.Y == canvasHeight
				and scrollingFrame.AbsoluteWindowSize.Y >= windowHeight - 1
		end)
		-- Let the size change reach the sidebar's padding update.
		task.wait()
	end)
end

test("has no top padding without a topbar inset", function()
	expect(renderTopPadding(nil)).toBe(0)
end)

test("pads its top so the search field starts below the topbar inset", function()
	local topbarInset = Rect.new(Vector2.new(120, 14), Vector2.new(900, 72))

	expect(renderTopPadding(topbarInset)).toBe(72)
end)

test("ignores a topbar inset that ends above the sidebar", function()
	local topbarInset = Rect.new(Vector2.new(120, -58), Vector2.new(900, -4))

	expect(renderTopPadding(topbarInset)).toBe(0)
end)

test("leaves story buttons full width when the list fits", function()
	local scrollingFrame, padding = renderStoryList()

	showStoryList(scrollingFrame, 160, 40)

	expect(scrollingFrame.AbsoluteCanvasSize.Y).toBe(40)
	expect(scrollingFrame.AbsoluteWindowSize.Y).toBeGreaterThan(40)
	expect(padding.PaddingRight.Offset).toBe(0)
end)

test("offsets story buttons by the scrollbar thickness when the list overflows", function()
	local scrollingFrame, padding = renderStoryList()

	showStoryList(scrollingFrame, 160, 480)

	expect(scrollingFrame.ScrollBarThickness).toBeGreaterThan(0)
	expect(padding.PaddingRight.Offset).toBe(scrollingFrame.ScrollBarThickness)
end)

test("drops the scrollbar offset once the story list fits again", function()
	local scrollingFrame, padding = renderStoryList()

	showStoryList(scrollingFrame, 160, 480)
	expect(padding.PaddingRight.Offset).toBe(scrollingFrame.ScrollBarThickness)

	showStoryList(scrollingFrame, 160, 40)
	expect(scrollingFrame.AbsoluteCanvasSize.Y).toBeLessThan(scrollingFrame.AbsoluteWindowSize.Y)
	expect(padding.PaddingRight.Offset).toBe(0)
end)
