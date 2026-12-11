//! The darkroom's node graph: the live pipeline drawn as a node editor.
//!
//! Modules are nodes, their sockets are pins, and the pipeline's
//! `connected_to_module` back-references are the links. Edits go through the
//! pipeline's recording API, so connecting/disconnecting/removing participates
//! in the existing undo history.
//!
//! The editor owns node positions once a module has been placed; this view
//! assigns the initial grid layout and mirrors the editor's positions back to
//! `Module.x`/`Module.y` so the next new module can avoid occupied slots.

const std = @import("std");

const ig = @import("cimgui");
const session = @import("session");
const pie = @import("pie");
const node_editor = @import("node_editor");

const slog = std.log.scoped(.graph);

/// Horizontal distance between layout columns. The node editor sizes cards
/// from their content, so this only needs to be wide enough for typical cards.
const layout_col_width: f32 = 260;
const layout_row_height: f32 = 150;
/// Keep in sync with `Options.node_min_content_width` below.
const node_min_content_width_em: f32 = 12;

const PinRef = struct {
    node: u64,
    index: u16,
    kind: node_editor.PinKind,
};

pub const GraphView = struct {
    allocator: std.mem.Allocator,
    editor: node_editor.Editor,

    /// Frames to wait before fitting: the editor measures new nodes over two
    /// frames, so `NavigateToContent` on the third has their real bounds.
    fit_frames: u8 = 0,
    depth: std.AutoHashMapUnmanaged(pie.pipeline.ModuleHandle, u32) = .empty,
    visiting: std.AutoHashMapUnmanaged(pie.pipeline.ModuleHandle, void) = .empty,
    slots: std.AutoHashMapUnmanaged(u32, u32) = .empty,
    /// Module ids whose initial position this view has already assigned.
    placed: std.AutoHashMapUnmanaged(u64, void) = .empty,

    pub fn init(allocator: std.mem.Allocator) !GraphView {
        var editor = try node_editor.Editor.init(.{ .node_min_content_width = node_min_content_width_em });
        applyTheme(&editor);
        return .{
            .allocator = allocator,
            .editor = editor,
        };
    }

    pub fn deinit(self: *GraphView) void {
        self.editor.deinit();
        self.depth.deinit(self.allocator);
        self.visiting.deinit(self.allocator);
        self.slots.deinit(self.allocator);
        self.placed.deinit(self.allocator);
        self.* = undefined;
    }

    /// Ask the next frame to center the graph in the canvas.
    pub fn requestFit(self: *GraphView) void {
        self.fit_frames = 3;
    }

    pub fn draw(self: *GraphView, s: *session.Session, rect: session.Rect) void {
        if (rect.w <= 0 or rect.h <= 0) return;

        self.ensurePositions(s) catch |err| {
            slog.warn("node graph layout failed: {s}", .{@errorName(err)});
        };

        const flags = ig.ImGuiWindowFlags_NoTitleBar |
            ig.ImGuiWindowFlags_NoResize |
            ig.ImGuiWindowFlags_NoMove |
            ig.ImGuiWindowFlags_NoScrollbar |
            ig.ImGuiWindowFlags_NoScrollWithMouse |
            ig.ImGuiWindowFlags_NoBackground |
            ig.ImGuiWindowFlags_NoSavedSettings |
            ig.ImGuiWindowFlags_NoBringToFrontOnFocus;

        ig.igPushStyleVarImVec2(ig.ImGuiStyleVar_WindowPadding, .{ .x = 0, .y = 0 });
        defer ig.igPopStyleVar();
        ig.igSetNextWindowPos(.{ .x = rect.x, .y = rect.y }, ig.ImGuiCond_Always);
        ig.igSetNextWindowSize(.{ .x = rect.w, .y = rect.h }, ig.ImGuiCond_Always);
        if (!ig.igBegin("##nodegraph", null, flags)) {
            ig.igEnd();
            return;
        }
        defer ig.igEnd();

        const canvas_size = ig.igGetContentRegionAvail();
        self.editor.begin("pie_nodegraph", .{ canvas_size.x, canvas_size.y });

        self.drawNodes(s);
        self.drawLinks(s);
        self.handleEdits(s);

        self.editor.end();
        self.syncPositions(s);

        if (self.fit_frames > 0) {
            self.fit_frames -= 1;
            if (self.fit_frames == 0) self.editor.navigateToContent(-1);
        }
    }

    // ------------------------------------------------------------------
    // submission
    // ------------------------------------------------------------------

    fn drawNodes(self: *GraphView, s: *session.Session) void {
        var it = s.pipeline.module_pool.liveHandles();
        while (it.next()) |handle| {
            const mod = s.pipeline.module_pool.getPtr(handle) catch continue;
            self.editor.beginNode(@intCast(handle.id));
            self.drawNodeContent(handle.id, mod);
            self.editor.endNode();
        }
    }

    fn drawNodeContent(self: *GraphView, node_id: u64, mod: *pie.api.Module) void {
        const disabled = !mod.flags.enabled;
        if (disabled) ig.igPushStyleColorImVec4(ig.ImGuiCol_Text, ig.ImVec4{ .x = 0.45, .y = 0.45, .z = 0.45, .w = 1 });
        defer if (disabled) ig.igPopStyleColor();

        var title_buf: [128]u8 = undefined;
        const title = std.fmt.bufPrint(&title_buf, "{s}:{s}", .{ mod.name, mod.id }) catch mod.name;

        var input_indices: [pie.api.MAX_SOCKETS]u16 = undefined;
        var output_indices: [pie.api.MAX_SOCKETS]u16 = undefined;
        var input_widths: [pie.api.MAX_SOCKETS]f32 = undefined;
        var output_widths: [pie.api.MAX_SOCKETS]f32 = undefined;
        var input_count: usize = 0;
        var output_count: usize = 0;
        for (mod.sockets, 0..) |maybe_socket, socket_index| {
            const socket = maybe_socket orelse continue;
            switch (socket.type.direction()) {
                .input => {
                    input_indices[input_count] = @intCast(socket_index);
                    input_widths[input_count] = textWidth(socket.name);
                    input_count += 1;
                },
                .output => {
                    output_indices[output_count] = @intCast(socket_index);
                    output_widths[output_count] = textWidth(socket.name);
                    output_count += 1;
                },
            }
        }

        // Right-align outputs against a width computed from our own text, not
        // from the node's previous width. Reading the node's size back into the
        // layout makes the node grow by the same amount every frame.
        const content_start_x = ig.igGetCursorPosX();
        const item_spacing_x = ig.igGetStyle().*.ItemSpacing.x;
        var content_w = @max(ig.igGetFontSize() * node_min_content_width_em, textWidth(title));
        const rows = @max(input_count, output_count);
        var row: usize = 0;
        while (row < rows) : (row += 1) {
            const in_w = if (row < input_count) input_widths[row] else 0;
            const out_w = if (row < output_count) output_widths[row] else 0;
            const row_w = if (row < input_count and row < output_count) in_w + item_spacing_x + out_w else in_w + out_w;
            content_w = @max(content_w, row_w);
        }

        text(title);

        row = 0;
        while (row < rows) : (row += 1) {
            if (row < input_count) {
                const socket_index = input_indices[row];
                const socket = mod.sockets[socket_index].?;
                self.editor.beginPin(pinId(node_id, socket_index, .input), .input);
                text(socket.name);
                self.editor.endPin();
            }
            if (row < output_count) {
                const socket_index = output_indices[row];
                const socket = mod.sockets[socket_index].?;
                if (row < input_count) ig.igSameLineEx(0, 0);
                const x = content_start_x + content_w - output_widths[row];
                ig.igSetCursorPosX(@max(content_start_x, x));
                self.editor.beginPin(pinId(node_id, socket_index, .output), .output);
                text(socket.name);
                self.editor.endPin();
            }
        }
    }

    fn drawLinks(self: *GraphView, s: *session.Session) void {
        var it = s.pipeline.module_pool.liveHandles();
        while (it.next()) |handle| {
            const dst = s.pipeline.module_pool.getPtr(handle) catch continue;
            for (dst.sockets, 0..) |maybe_socket, dst_index| {
                const socket = maybe_socket orelse continue;
                const connection = socket.connected_to_module orelse continue;
                _ = s.pipeline.module_pool.getPtr(connection.item) catch continue;

                const start = pinId(connection.item.id, @intCast(connection.socket_idx), .output);
                const end = pinId(handle.id, @intCast(dst_index), .input);
                _ = self.editor.link(linkId(start, end), start, end, .{ 0, 0, 0, 0 }, 2);
            }
        }
    }

    // ------------------------------------------------------------------
    // edits
    // ------------------------------------------------------------------

    fn handleEdits(self: *GraphView, s: *session.Session) void {
        // pthom only checks ImGuiKey_Delete (forward delete on macOS). Map the
        // backspace key most keyboards label "Delete" to the same queue.
        if (self.editor.isActive() and ig.igIsKeyPressedEx(ig.ImGuiKey_Backspace, false)) {
            self.queueSelectionForDeletion();
        }

        if (self.editor.beginCreate(.{ 0, 0, 0, 0 }, 2)) {
            defer self.editor.endCreate();

            if (self.editor.queryNewLink()) |candidate| {
                const a = self.findPin(s, candidate.start);
                const b = self.findPin(s, candidate.end);

                if (a != null and b != null) {
                    var from = a.?;
                    var to = b.?;
                    if (from.kind == .input and to.kind == .output) {
                        const tmp = from;
                        from = to;
                        to = tmp;
                    }

                    if (from.kind == .output and to.kind == .input and self.compatible(s, from, to)) {
                        if (self.editor.acceptNewItem(.{ 0, 0, 0, 0 }, 2)) self.connect(s, from, to);
                    } else {
                        self.editor.rejectNewItem(.{ 1, 0, 0, 1 }, 2);
                    }
                } else {
                    self.editor.rejectNewItem(.{ 1, 0, 0, 1 }, 2);
                }
            }
        }

        if (self.editor.beginDelete()) {
            defer self.editor.endDelete();

            // Links first, so the history records explicit disconnects.
            while (self.editor.queryDeletedLink()) |deleted| {
                if (!self.editor.acceptDeletedItem(true)) continue;
                const pin = self.findPin(s, deleted.end) orelse self.findPin(s, deleted.start) orelse continue;
                if (pin.kind == .input) self.disconnectInput(s, pin);
            }

            while (self.editor.queryDeletedNode()) |node| {
                if (!self.editor.acceptDeletedItem(true)) continue;
                self.removeModuleAndLinks(s, @intCast(node));
                _ = self.placed.remove(node);
            }

            s.requestRun();
        }
    }

    fn queueSelectionForDeletion(self: *GraphView) void {
        var nodes: [pie.pipeline.MAX_MODULES]node_editor.NodeId = undefined;
        for (self.editor.getSelectedNodes(&nodes)) |id| _ = self.editor.deleteNode(id);

        var links: [pie.pipeline.MAX_MODULES * pie.api.MAX_SOCKETS]node_editor.LinkId = undefined;
        for (self.editor.getSelectedLinks(&links)) |id| _ = self.editor.deleteLink(id);
    }

    fn compatible(self: *GraphView, s: *session.Session, from: PinRef, to: PinRef) bool {
        _ = self;
        const src = s.pipeline.module_pool.getPtr(.{ .id = from.node }) catch return false;
        const dst = s.pipeline.module_pool.getPtr(.{ .id = to.node }) catch return false;
        const src_socket = if (src.sockets[from.index]) |*socket| socket else return false;
        const dst_socket = if (dst.sockets[to.index]) |*socket| socket else return false;
        return pie.api.Socket.areCompatible(src_socket, dst_socket);
    }

    fn connect(self: *GraphView, s: *session.Session, from: PinRef, to: PinRef) void {
        _ = self;
        const src = s.pipeline.module_pool.getPtr(.{ .id = from.node }) catch return;
        const dst = s.pipeline.module_pool.getPtr(.{ .id = to.node }) catch return;

        const src_socket = if (src.sockets[from.index]) |*socket| socket else return;
        const dst_socket = if (dst.sockets[to.index]) |*socket| socket else return;

        if (!pie.api.Socket.areCompatible(src_socket, dst_socket)) {
            slog.warn("rejected link: incompatible sockets", .{});
            return;
        }

        // an input takes one upstream: replace the existing connection first
        if (dst_socket.connected_to_module != null) {
            s.pipeline.disconnectModule(.{ .id = to.node }, dst_socket.name) catch |err| {
                slog.warn("could not disconnect old link: {s}", .{@errorName(err)});
                return;
            };
        }

        s.pipeline.connectModules(
            .{ .id = from.node },
            src_socket.name,
            .{ .id = to.node },
            dst_socket.name,
        ) catch |err| {
            slog.warn("could not connect modules: {s}", .{@errorName(err)});
            return;
        };

        s.requestRun();
    }

    fn disconnectInput(self: *GraphView, s: *session.Session, pin: PinRef) void {
        _ = self;
        const mod = s.pipeline.module_pool.getPtr(.{ .id = pin.node }) catch return;
        const socket = if (mod.sockets[pin.index]) |*sock| sock else return;
        if (socket.connected_to_module == null) return;

        s.pipeline.disconnectModule(.{ .id = pin.node }, socket.name) catch |err| {
            slog.warn("could not disconnect link: {s}", .{@errorName(err)});
            return;
        };
        s.requestRun();
    }

    fn removeModuleAndLinks(self: *GraphView, s: *session.Session, id: u64) void {
        _ = self;
        // clear every input that still points at the doomed module, otherwise
        // the socket keeps a dangling handle
        var it = s.pipeline.module_pool.liveHandles();
        while (it.next()) |handle| {
            const mod = s.pipeline.module_pool.getPtr(handle) catch continue;
            for (mod.sockets) |maybe_socket| {
                const socket = maybe_socket orelse continue;
                const connection = socket.connected_to_module orelse continue;
                if (connection.item.id != id) continue;
                s.pipeline.disconnectModule(handle, socket.name) catch {};
            }
        }

        s.pipeline.removeModule(.{ .id = id }) catch |err| {
            slog.warn("could not remove module: {s}", .{@errorName(err)});
        };
    }

    fn findPin(self: *GraphView, s: *session.Session, id: node_editor.PinId) ?PinRef {
        _ = self;
        var it = s.pipeline.module_pool.liveHandles();
        while (it.next()) |handle| {
            const mod = s.pipeline.module_pool.getPtr(handle) catch continue;
            for (mod.sockets, 0..) |maybe_socket, socket_index| {
                const socket = maybe_socket orelse continue;
                const kind: node_editor.PinKind = switch (socket.type.direction()) {
                    .input => .input,
                    .output => .output,
                };
                if (pinId(handle.id, @intCast(socket_index), kind) != id) continue;
                return .{ .node = handle.id, .index = @intCast(socket_index), .kind = kind };
            }
        }
        return null;
    }

    // ------------------------------------------------------------------
    // initial layout
    // ------------------------------------------------------------------

    /// Lay out modules that have never been placed: rank = longest path from a
    /// source, so the default linear pipelines read left to right.
    fn ensurePositions(self: *GraphView, s: *session.Session) !void {
        var needs_layout = false;
        var probe = s.pipeline.module_pool.liveHandles();
        while (probe.next()) |handle| {
            if (!self.placed.contains(handle.id)) {
                needs_layout = true;
                break;
            }
        }
        if (!needs_layout) return;

        self.depth.clearRetainingCapacity();
        self.visiting.clearRetainingCapacity();
        self.slots.clearRetainingCapacity();

        var it = s.pipeline.module_pool.liveHandles();
        while (it.next()) |handle| _ = try self.moduleDepth(s, handle);

        // reserve the vertical slots already taken by placed nodes
        it = s.pipeline.module_pool.liveHandles();
        while (it.next()) |handle| {
            if (!self.placed.contains(handle.id)) continue;
            const depth = self.depth.get(handle) orelse 0;
            const slot_gop = try self.slots.getOrPut(self.allocator, depth);
            if (!slot_gop.found_existing) slot_gop.value_ptr.* = 0;
            slot_gop.value_ptr.* += 1;
        }

        it = s.pipeline.module_pool.liveHandles();
        while (it.next()) |handle| {
            const mod = s.pipeline.module_pool.getPtr(handle) catch continue;
            if (self.placed.contains(handle.id)) continue;

            const depth = self.depth.get(handle) orelse 0;
            const slot_gop = try self.slots.getOrPut(self.allocator, depth);
            if (!slot_gop.found_existing) slot_gop.value_ptr.* = 0;
            const slot = slot_gop.value_ptr.*;
            slot_gop.value_ptr.* += 1;

            mod.x = 40.0 + @as(f32, @floatFromInt(depth)) * layout_col_width;
            mod.y = 40.0 + @as(f32, @floatFromInt(slot)) * layout_row_height;
            try self.placed.put(self.allocator, handle.id, {});
            self.editor.setNodePosition(@intCast(handle.id), .{ mod.x, mod.y });
            self.fit_frames = 3;
        }
    }

    fn moduleDepth(self: *GraphView, s: *session.Session, handle: pie.pipeline.ModuleHandle) !u32 {
        if (self.depth.get(handle)) |depth| return depth;
        if (self.visiting.contains(handle)) return 0;

        try self.visiting.put(self.allocator, handle, {});
        defer _ = self.visiting.remove(handle);

        var depth: u32 = 0;
        const mod = s.pipeline.module_pool.getPtr(handle) catch return 0;
        for (mod.sockets) |maybe_socket| {
            const socket = maybe_socket orelse continue;
            const connection = socket.connected_to_module orelse continue;
            if (connection.item.id == handle.id) continue;
            const parent_depth = try self.moduleDepth(s, connection.item);
            depth = @max(depth, parent_depth + 1);
        }

        try self.depth.put(self.allocator, handle, depth);
        return depth;
    }

    /// Mirror the editor's positions back into the model. The editor applies a
    /// drag before `End`, so this runs once per frame after it.
    fn syncPositions(self: *GraphView, s: *session.Session) void {
        var it = s.pipeline.module_pool.liveHandles();
        while (it.next()) |handle| {
            const mod = s.pipeline.module_pool.getPtr(handle) catch continue;
            const pos = self.editor.getNodePosition(@intCast(handle.id));
            if (!std.math.isFinite(pos[0]) or !std.math.isFinite(pos[1])) continue;
            if (@abs(pos[0]) > 1.0e9 or @abs(pos[1]) > 1.0e9) continue;
            if (pos[0] != mod.x or pos[1] != mod.y) {
                mod.x = pos[0];
                mod.y = pos[1];
            }
        }
    }
};

/// Stable pin id from the module id, socket index and direction. A 64-bit hash
/// keeps the editor's global id space independent of the pool's layout.
fn pinId(node: u64, index: u16, kind: node_editor.PinKind) node_editor.PinId {
    var hasher = std.hash.Wyhash.init(0x7069655f70696e); // "pie_pin"
    hasher.update(std.mem.asBytes(&node));
    hasher.update(std.mem.asBytes(&index));
    const tag: u8 = @intCast(@intFromEnum(kind));
    hasher.update(&.{tag});
    return @intCast(hasher.final() | 1);
}

fn linkId(start: node_editor.PinId, end: node_editor.PinId) node_editor.LinkId {
    var hasher = std.hash.Wyhash.init(0x7069655f6c696e6b); // "pie_link"
    hasher.update(std.mem.asBytes(&start));
    hasher.update(std.mem.asBytes(&end));
    return @intCast(hasher.final() | 1);
}

fn text(value: []const u8) void {
    if (value.len == 0) return;
    ig.igTextUnformattedEx(value.ptr, value.ptr + value.len);
}

fn textWidth(value: []const u8) f32 {
    if (value.len == 0) return 0;
    return ig.igCalcTextSizeEx(value.ptr, value.ptr + value.len, false, -1).x;
}

fn applyTheme(editor: *node_editor.Editor) void {
    editor.setStyleColor(.bg, .{ 0.105, 0.105, 0.105, 1 });
    editor.setStyleColor(.grid, .{ 0.16, 0.16, 0.16, 1 });
    editor.setStyleColor(.node_bg, .{ 0.17, 0.17, 0.17, 1 });
    editor.setStyleColor(.node_border, .{ 0.26, 0.26, 0.26, 1 });
    editor.setStyleColor(.hov_node_border, .{ 0.36, 0.62, 1.00, 1 });
    editor.setStyleColor(.sel_node_border, .{ 0.36, 0.62, 1.00, 1 });
    editor.setStyleColor(.node_sel_rect, .{ 0.26, 0.59, 0.98, 0.16 });
    editor.setStyleColor(.node_sel_rect_border, .{ 0.26, 0.59, 0.98, 0.85 });
    editor.setStyleColor(.hov_link_border, .{ 0.86, 0.88, 0.92, 1 });
    editor.setStyleColor(.sel_link_border, .{ 0.36, 0.62, 1.00, 1 });
    editor.setStyleColor(.highlight_link_border, .{ 0.50, 0.55, 0.63, 1 });
    editor.setStyleColor(.link_sel_rect, .{ 0.26, 0.59, 0.98, 0.16 });
    editor.setStyleColor(.link_sel_rect_border, .{ 0.26, 0.59, 0.98, 0.85 });
    editor.setStyleColor(.pin_rect, .{ 0.55, 0.60, 0.68, 0.60 });
    editor.setStyleColor(.pin_rect_border, .{ 0.55, 0.60, 0.68, 1 });
    editor.setStyleColor(.flow, .{ 0.36, 0.62, 1.00, 1 });
    editor.setStyleColor(.flow_marker, .{ 0.86, 0.88, 0.92, 1 });
    editor.setStyleColor(.group_bg, .{ 0.17, 0.17, 0.17, 0.60 });
    editor.setStyleColor(.group_border, .{ 0.26, 0.26, 0.26, 1 });

    editor.setStyleFloat(.node_rounding, 6);
    editor.setStyleFloat(.node_border_width, 1);
    editor.setStyleFloat(.hovered_node_border_width, 2);
    editor.setStyleFloat(.selected_node_border_width, 2);
    editor.setStyleFloat(.pin_rounding, 4);
    editor.setStyleFloat(.pin_border_width, 1);
    editor.setStyleFloat(.link_strength, 100);
    editor.setStyleFloat(.scroll_duration, 0.25);
    editor.setStyleFloat(.group_rounding, 6);
    editor.setStyleFloat(.group_border_width, 1);
    editor.setStyleVec4(.node_padding, .{ 8, 8, 8, 8 });
    editor.setStyleVec2(.grid_size, .{ 32, 32 });
}
