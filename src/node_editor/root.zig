//! Zig bindings for pthom/imgui-node-editor.
//!
//! The C++ implementation is compiled from `third_party/imgui-node-editor`;
//! `shim.cpp` exposes the small C ABI this file calls. ImGui itself stays on
//! the existing cimgui module: widgets drawn between `beginNode`/`endNode`
//! use the normal `ig.*` calls and share the same ImGui context.
//!
//! IDs are pointer-sized, matching upstream. Pin and link IDs are chosen by
//! the caller and must be stable across frames.

pub const NodeId = usize;
pub const PinId = usize;
pub const LinkId = usize;

/// Mouse-button indices match Dear ImGui: 0 left, 1 right, 2 middle.
pub const MouseButtons = struct {
    drag: c_int = 0,
    select: c_int = 0,
    navigate: c_int = 1,
    context_menu: c_int = 1,
};

pub const CanvasSizeMode = enum(c_int) {
    fit_vertical_view = 0,
    fit_horizontal_view = 1,
    center_only = 2,
};

pub const PinKind = enum(c_int) {
    input = 0,
    output = 1,
};

pub const FlowDirection = enum(c_int) {
    forward = 0,
    backward = 1,
};

/// `Style::Colors` indices. Keep in sync with upstream `StyleColor`.
pub const StyleColor = enum(c_int) {
    bg,
    grid,
    node_bg,
    node_border,
    hov_node_border,
    sel_node_border,
    node_sel_rect,
    node_sel_rect_border,
    hov_link_border,
    sel_link_border,
    highlight_link_border,
    link_sel_rect,
    link_sel_rect_border,
    pin_rect,
    pin_rect_border,
    flow,
    flow_marker,
    group_bg,
    group_border,
};

/// `Style` field selectors for `setStyleFloat` / `setStyleVec2` / `setStyleVec4`.
pub const StyleVar = enum(c_int) {
    node_padding,
    node_rounding,
    node_border_width,
    hovered_node_border_width,
    selected_node_border_width,
    pin_rounding,
    pin_border_width,
    link_strength,
    source_direction,
    target_direction,
    scroll_duration,
    flow_marker_distance,
    flow_speed,
    flow_duration,
    pivot_alignment,
    pivot_size,
    pivot_scale,
    pin_corners,
    pin_radius,
    pin_arrow_size,
    pin_arrow_width,
    group_rounding,
    group_border_width,
    highlight_connected_links,
    snap_link_to_pin_dir,
    hovered_node_border_offset,
    selected_node_border_offset,
    grid_size,
};

pub const Options = struct {
    /// Null disables the editor's own JSON layout file; pie keeps positions in
    /// the session model instead.
    settings_file: ?[*:0]const u8 = null,
    canvas_size_mode: CanvasSizeMode = .fit_vertical_view,
    mouse_buttons: MouseButtons = .{},
    smooth_zoom: bool = true,
    smooth_zoom_power: f32 = 1.15,
    /// Make separators, headers and wrapped text stop at the node border, and
    /// give slider/input widgets a stable default width.
    force_content_width: bool = true,
    node_min_content_width: f32 = 12,
};

const Config = opaque {};
const Context = opaque {};

extern fn pne_config_create() ?*Config;
extern fn pne_config_destroy(config: *Config) void;
extern fn pne_config_set_settings_file(config: *Config, path: ?[*:0]const u8) void;
extern fn pne_config_set_canvas_size_mode(config: *Config, mode: c_int) void;
extern fn pne_config_set_mouse_buttons(config: *Config, drag: c_int, select: c_int, navigate: c_int, context: c_int) void;
extern fn pne_config_set_smooth_zoom(config: *Config, enabled: bool, power: f32) void;
extern fn pne_config_set_force_content_width(config: *Config, enabled: bool, min_width_em: f32) void;

extern fn pne_create_editor(config: *const Config) ?*Context;
extern fn pne_destroy_editor(context: *Context) void;
extern fn pne_set_current_editor(context: ?*Context) void;
extern fn pne_get_current_editor() ?*Context;

extern fn pne_begin(id: [*:0]const u8, width: f32, height: f32) void;
extern fn pne_end() void;
extern fn pne_navigate_to_content(duration: f32) void;
extern fn pne_navigate_to_selection(zoom_in: bool, duration: f32) void;
extern fn pne_suspend() void;
extern fn pne_resume() void;
extern fn pne_is_suspended() bool;
extern fn pne_is_active() bool;

extern fn pne_begin_node(id: NodeId) void;
extern fn pne_end_node() void;
extern fn pne_set_next_node_min_content_width(width_em: f32) void;
extern fn pne_set_node_position(id: NodeId, x: f32, y: f32) void;
extern fn pne_get_node_position(id: NodeId, x: *f32, y: *f32) void;
extern fn pne_get_node_size(id: NodeId, width: *f32, height: *f32) void;
extern fn pne_set_node_z_position(id: NodeId, z: f32) void;
extern fn pne_get_node_z_position(id: NodeId) f32;
extern fn pne_center_node_on_screen(id: NodeId) void;
extern fn pne_group(width: f32, height: f32) void;

extern fn pne_begin_pin(id: PinId, kind: c_int) void;
extern fn pne_end_pin() void;
extern fn pne_pin_had_any_links(id: PinId) bool;

extern fn pne_link(id: LinkId, start: PinId, end: PinId, r: f32, g: f32, b: f32, a: f32, thickness: f32) bool;
extern fn pne_flow(id: LinkId, direction: c_int) void;

extern fn pne_begin_create(r: f32, g: f32, b: f32, a: f32, thickness: f32) bool;
extern fn pne_query_new_link(start: *NodeId, end: *NodeId) bool;
extern fn pne_query_new_node(pin: *PinId) bool;
extern fn pne_accept_new_item(r: f32, g: f32, b: f32, a: f32, thickness: f32) bool;
extern fn pne_reject_new_item(r: f32, g: f32, b: f32, a: f32, thickness: f32) void;
extern fn pne_end_create() void;

extern fn pne_begin_delete() bool;
extern fn pne_query_deleted_link(link: *LinkId, start: *PinId, end: *PinId) bool;
extern fn pne_query_deleted_node(node: *NodeId) bool;
extern fn pne_accept_deleted_item(delete_dependencies: bool) bool;
extern fn pne_reject_deleted_item() void;
extern fn pne_end_delete() void;
extern fn pne_delete_node(id: NodeId) bool;
extern fn pne_delete_link(id: LinkId) bool;

extern fn pne_has_selection_changed() bool;
extern fn pne_selected_object_count() c_int;
extern fn pne_get_selected_nodes(nodes: [*]NodeId, capacity: c_int) c_int;
extern fn pne_get_selected_links(links: [*]LinkId, capacity: c_int) c_int;
extern fn pne_is_node_selected(id: NodeId) bool;
extern fn pne_is_link_selected(id: LinkId) bool;
extern fn pne_clear_selection() void;
extern fn pne_select_node(id: NodeId, append: bool) void;
extern fn pne_select_link(id: LinkId, append: bool) void;
extern fn pne_deselect_node(id: NodeId) void;
extern fn pne_deselect_link(id: LinkId) void;

extern fn pne_hovered_node() NodeId;
extern fn pne_hovered_pin() PinId;
extern fn pne_hovered_link() LinkId;
extern fn pne_show_node_context_menu(id: *NodeId) bool;
extern fn pne_show_pin_context_menu(id: *PinId) bool;
extern fn pne_show_link_context_menu(id: *LinkId) bool;
extern fn pne_show_background_context_menu() bool;

extern fn pne_screen_to_canvas(x: *f32, y: *f32) void;
extern fn pne_canvas_to_screen(x: *f32, y: *f32) void;
extern fn pne_get_mouse_pos_on_canvas(x: *f32, y: *f32) void;
extern fn pne_get_zoom() f32;
extern fn pne_set_zoom(zoom: f32) void;
extern fn pne_is_navigating() bool;

extern fn pne_style_set_color(index: c_int, r: f32, g: f32, b: f32, a: f32) void;
extern fn pne_style_set_float(index: c_int, value: f32) void;
extern fn pne_style_set_vec2(index: c_int, x: f32, y: f32) void;
extern fn pne_style_set_vec4(index: c_int, x: f32, y: f32, z: f32, w: f32) void;
extern fn pne_style_set_angled_links(enabled: bool) void;

pub const LinkCandidate = struct {
    start: PinId,
    end: PinId,
};

pub const DeletedLink = struct {
    id: LinkId,
    start: PinId,
    end: PinId,
};

/// One editor context. pthom's API is global ("current editor"), so keep this
/// alive for the lifetime of the graph view.
pub const Editor = struct {
    context: *Context,
    config: *Config,

    pub fn init(options: Options) !Editor {
        const config = pne_config_create() orelse return error.CreateFailed;
        errdefer pne_config_destroy(config);

        pne_config_set_settings_file(config, options.settings_file);
        pne_config_set_canvas_size_mode(config, @intFromEnum(options.canvas_size_mode));
        pne_config_set_mouse_buttons(
            config,
            options.mouse_buttons.drag,
            options.mouse_buttons.select,
            options.mouse_buttons.navigate,
            options.mouse_buttons.context_menu,
        );
        pne_config_set_smooth_zoom(config, options.smooth_zoom, options.smooth_zoom_power);
        pne_config_set_force_content_width(config, options.force_content_width, options.node_min_content_width);

        const context = pne_create_editor(config) orelse return error.CreateFailed;
        pne_set_current_editor(context);
        return .{ .context = context, .config = config };
    }

    pub fn deinit(self: *Editor) void {
        if (pne_get_current_editor() == self.context) pne_set_current_editor(null);
        pne_destroy_editor(self.context);
        pne_config_destroy(self.config);
        self.* = undefined;
    }

    // --- frame -------------------------------------------------------------

    pub fn begin(self: *Editor, id: [*:0]const u8, size: [2]f32) void {
        _ = self;
        pne_begin(id, size[0], size[1]);
    }

    pub fn end(self: *Editor) void {
        _ = self;
        pne_end();
    }

    pub fn navigateToContent(self: *Editor, duration: f32) void {
        _ = self;
        pne_navigate_to_content(duration);
    }

    pub fn navigateToSelection(self: *Editor, zoom_in: bool, duration: f32) void {
        _ = self;
        pne_navigate_to_selection(zoom_in, duration);
    }

    pub fn suspendCanvas(self: *Editor) void {
        _ = self;
        pne_suspend();
    }

    pub fn resumeCanvas(self: *Editor) void {
        _ = self;
        pne_resume();
    }

    pub fn isSuspended(self: *Editor) bool {
        _ = self;
        return pne_is_suspended();
    }

    pub fn isActive(self: *Editor) bool {
        _ = self;
        return pne_is_active();
    }

    // --- nodes -------------------------------------------------------------

    pub fn beginNode(self: *Editor, id: NodeId) void {
        _ = self;
        pne_begin_node(id);
    }

    pub fn endNode(self: *Editor) void {
        _ = self;
        pne_end_node();
    }

    pub fn setNextNodeMinContentWidth(self: *Editor, width_em: f32) void {
        _ = self;
        pne_set_next_node_min_content_width(width_em);
    }

    pub fn setNodePosition(self: *Editor, id: NodeId, pos: [2]f32) void {
        _ = self;
        pne_set_node_position(id, pos[0], pos[1]);
    }

    pub fn getNodePosition(self: *Editor, id: NodeId) [2]f32 {
        _ = self;
        var pos: [2]f32 = .{ 0, 0 };
        pne_get_node_position(id, &pos[0], &pos[1]);
        return pos;
    }

    pub fn getNodeSize(self: *Editor, id: NodeId) [2]f32 {
        _ = self;
        var size: [2]f32 = .{ 0, 0 };
        pne_get_node_size(id, &size[0], &size[1]);
        return size;
    }

    pub fn setNodeZPosition(self: *Editor, id: NodeId, z: f32) void {
        _ = self;
        pne_set_node_z_position(id, z);
    }

    pub fn getNodeZPosition(self: *Editor, id: NodeId) f32 {
        _ = self;
        return pne_get_node_z_position(id);
    }

    pub fn centerNodeOnScreen(self: *Editor, id: NodeId) void {
        _ = self;
        pne_center_node_on_screen(id);
    }

    pub fn group(self: *Editor, size: [2]f32) void {
        _ = self;
        pne_group(size[0], size[1]);
    }

    // --- pins --------------------------------------------------------------

    pub fn beginPin(self: *Editor, id: PinId, kind: PinKind) void {
        _ = self;
        pne_begin_pin(id, @intFromEnum(kind));
    }

    pub fn endPin(self: *Editor) void {
        _ = self;
        pne_end_pin();
    }

    pub fn pinHadAnyLinks(self: *Editor, id: PinId) bool {
        _ = self;
        return pne_pin_had_any_links(id);
    }

    // --- links -------------------------------------------------------------

    pub fn link(self: *Editor, id: LinkId, start: PinId, end_pin: PinId, color: [4]f32, thickness: f32) bool {
        _ = self;
        return pne_link(id, start, end_pin, color[0], color[1], color[2], color[3], thickness);
    }

    pub fn flow(self: *Editor, id: LinkId, direction: FlowDirection) void {
        _ = self;
        pne_flow(id, @intFromEnum(direction));
    }

    // --- create ------------------------------------------------------------

    pub fn beginCreate(self: *Editor, color: [4]f32, thickness: f32) bool {
        _ = self;
        return pne_begin_create(color[0], color[1], color[2], color[3], thickness);
    }

    pub fn queryNewLink(self: *Editor) ?LinkCandidate {
        _ = self;
        var start: PinId = 0;
        var end_pin: PinId = 0;
        if (!pne_query_new_link(&start, &end_pin)) return null;
        return .{ .start = start, .end = end_pin };
    }

    pub fn queryNewNode(self: *Editor) ?PinId {
        _ = self;
        var pin: PinId = 0;
        if (!pne_query_new_node(&pin)) return null;
        return pin;
    }

    pub fn acceptNewItem(self: *Editor, color: [4]f32, thickness: f32) bool {
        _ = self;
        return pne_accept_new_item(color[0], color[1], color[2], color[3], thickness);
    }

    pub fn rejectNewItem(self: *Editor, color: [4]f32, thickness: f32) void {
        _ = self;
        pne_reject_new_item(color[0], color[1], color[2], color[3], thickness);
    }

    pub fn endCreate(self: *Editor) void {
        _ = self;
        pne_end_create();
    }

    // --- delete ------------------------------------------------------------

    pub fn beginDelete(self: *Editor) bool {
        _ = self;
        return pne_begin_delete();
    }

    pub fn queryDeletedLink(self: *Editor) ?DeletedLink {
        _ = self;
        var id: LinkId = 0;
        var start: PinId = 0;
        var end_pin: PinId = 0;
        if (!pne_query_deleted_link(&id, &start, &end_pin)) return null;
        return .{ .id = id, .start = start, .end = end_pin };
    }

    pub fn queryDeletedNode(self: *Editor) ?NodeId {
        _ = self;
        var id: NodeId = 0;
        if (!pne_query_deleted_node(&id)) return null;
        return id;
    }

    pub fn acceptDeletedItem(self: *Editor, delete_dependencies: bool) bool {
        _ = self;
        return pne_accept_deleted_item(delete_dependencies);
    }

    pub fn rejectDeletedItem(self: *Editor) void {
        _ = self;
        pne_reject_deleted_item();
    }

    pub fn endDelete(self: *Editor) void {
        _ = self;
        pne_end_delete();
    }

    pub fn deleteNode(self: *Editor, id: NodeId) bool {
        _ = self;
        return pne_delete_node(id);
    }

    pub fn deleteLink(self: *Editor, id: LinkId) bool {
        _ = self;
        return pne_delete_link(id);
    }

    // --- selection ---------------------------------------------------------

    pub fn hasSelectionChanged(self: *Editor) bool {
        _ = self;
        return pne_has_selection_changed();
    }

    pub fn selectedObjectCount(self: *Editor) c_int {
        _ = self;
        return pne_selected_object_count();
    }

    pub fn getSelectedNodes(self: *Editor, buffer: []NodeId) []NodeId {
        _ = self;
        if (buffer.len == 0) return buffer[0..0];
        const count: usize = @intCast(pne_get_selected_nodes(buffer.ptr, @intCast(buffer.len)));
        return buffer[0..count];
    }

    pub fn getSelectedLinks(self: *Editor, buffer: []LinkId) []LinkId {
        _ = self;
        if (buffer.len == 0) return buffer[0..0];
        const count: usize = @intCast(pne_get_selected_links(buffer.ptr, @intCast(buffer.len)));
        return buffer[0..count];
    }

    pub fn isNodeSelected(self: *Editor, id: NodeId) bool {
        _ = self;
        return pne_is_node_selected(id);
    }

    pub fn isLinkSelected(self: *Editor, id: LinkId) bool {
        _ = self;
        return pne_is_link_selected(id);
    }

    pub fn clearSelection(self: *Editor) void {
        _ = self;
        pne_clear_selection();
    }

    pub fn selectNode(self: *Editor, id: NodeId, append: bool) void {
        _ = self;
        pne_select_node(id, append);
    }

    pub fn selectLink(self: *Editor, id: LinkId, append: bool) void {
        _ = self;
        pne_select_link(id, append);
    }

    pub fn deselectNode(self: *Editor, id: NodeId) void {
        _ = self;
        pne_deselect_node(id);
    }

    pub fn deselectLink(self: *Editor, id: LinkId) void {
        _ = self;
        pne_deselect_link(id);
    }

    // --- hover / context menus --------------------------------------------

    pub fn hoveredNode(self: *Editor) NodeId {
        _ = self;
        return pne_hovered_node();
    }

    pub fn hoveredPin(self: *Editor) PinId {
        _ = self;
        return pne_hovered_pin();
    }

    pub fn hoveredLink(self: *Editor) LinkId {
        _ = self;
        return pne_hovered_link();
    }

    pub fn showNodeContextMenu(self: *Editor) ?NodeId {
        _ = self;
        var id: NodeId = 0;
        return if (pne_show_node_context_menu(&id)) id else null;
    }

    pub fn showPinContextMenu(self: *Editor) ?PinId {
        _ = self;
        var id: PinId = 0;
        return if (pne_show_pin_context_menu(&id)) id else null;
    }

    pub fn showLinkContextMenu(self: *Editor) ?LinkId {
        _ = self;
        var id: LinkId = 0;
        return if (pne_show_link_context_menu(&id)) id else null;
    }

    pub fn showBackgroundContextMenu(self: *Editor) bool {
        _ = self;
        return pne_show_background_context_menu();
    }

    // --- coordinates / view ------------------------------------------------

    pub fn screenToCanvas(self: *Editor, pos: [2]f32) [2]f32 {
        _ = self;
        var p = pos;
        pne_screen_to_canvas(&p[0], &p[1]);
        return p;
    }

    pub fn canvasToScreen(self: *Editor, pos: [2]f32) [2]f32 {
        _ = self;
        var p = pos;
        pne_canvas_to_screen(&p[0], &p[1]);
        return p;
    }

    pub fn getMousePosOnCanvas(self: *Editor) [2]f32 {
        _ = self;
        var p: [2]f32 = .{ 0, 0 };
        pne_get_mouse_pos_on_canvas(&p[0], &p[1]);
        return p;
    }

    pub fn getZoom(self: *Editor) f32 {
        _ = self;
        return pne_get_zoom();
    }

    pub fn setZoom(self: *Editor, zoom: f32) void {
        _ = self;
        pne_set_zoom(zoom);
    }

    pub fn isNavigating(self: *Editor) bool {
        _ = self;
        return pne_is_navigating();
    }

    // --- style -------------------------------------------------------------

    pub fn setStyleColor(self: *Editor, color: StyleColor, rgba: [4]f32) void {
        _ = self;
        pne_style_set_color(@intFromEnum(color), rgba[0], rgba[1], rgba[2], rgba[3]);
    }

    pub fn setStyleFloat(self: *Editor, var_: StyleVar, value: f32) void {
        _ = self;
        pne_style_set_float(@intFromEnum(var_), value);
    }

    pub fn setStyleVec2(self: *Editor, var_: StyleVar, value: [2]f32) void {
        _ = self;
        pne_style_set_vec2(@intFromEnum(var_), value[0], value[1]);
    }

    pub fn setStyleVec4(self: *Editor, var_: StyleVar, value: [4]f32) void {
        _ = self;
        pne_style_set_vec4(@intFromEnum(var_), value[0], value[1], value[2], value[3]);
    }

    pub fn setStyleAngledLinks(self: *Editor, enabled: bool) void {
        _ = self;
        pne_style_set_angled_links(enabled);
    }
};
