//! Parameter widgets shared by the sidebar panel and node bodies.
//!
//! The panel gives each parameter a visible label next to its widget. Node
//! bodies are narrow, so there the name becomes a text row above a widget with
//! a hidden `##` label. Both modes read and write the live parameter bytes and
//! go through `Session.setParam`, so undo behaviour is identical.

const std = @import("std");
const ig = @import("cimgui");
const session = @import("session");
const pie = @import("pie");
const imnodes = @import("imnodes");
const ui = pie.ui;

/// Inline capacity of a string parameter, matching the engine's `max_str_bytes`.
const max_str_bytes = 256;

pub const Mode = enum { panel, node };

/// Rows a module body needs, split by the line height they use. Framed widgets
/// are as tall as `GetFrameHeight()`; plain text rows as tall as the font.
pub const Rows = struct {
    text: usize = 0,
    frame: usize = 0,

    pub fn total(self: Rows) usize {
        return self.text + self.frame;
    }

    pub fn add(a: Rows, b: Rows) Rows {
        return .{ .text = a.text + b.text, .frame = a.frame + b.frame };
    }
};

/// Rows the control needs when drawn in a node body. Must match `drawParam`;
/// invalid or skipped parameters contribute nothing.
pub fn rows(param: *const pie.api.Param, control: ui.Control) Rows {
    return switch (control) {
        .slider => switch (param.desc.typ) {
            .f32, .i32 => .{ .text = 1, .frame = 1 },
            else => .{},
        },
        .sliders => |sliders| blk: {
            if (param.desc.typ != .f32) break :blk .{};
            const n = @min(sliders.n, @as(usize, param.desc.len));
            if (n == 0 or n > 4) break :blk .{};
            break :blk .{ .text = 1, .frame = n };
        },
        .combo => |combo| if (combo.items.len == 0) .{} else .{ .text = 1, .frame = 1 },
        .checkbox => switch (param.desc.typ) {
            .i32 => .{ .frame = 1 },
            else => .{},
        },
        .text => switch (param.desc.typ) {
            .str => .{ .text = 1, .frame = 1 },
            else => .{},
        },
        .readonly => .{ .text = 1 },
    };
}

/// Rows needed by every parameter the module exposes in the editor.
pub fn moduleRows(mod: *const pie.api.Module) Rows {
    var total = Rows{};
    for (mod.params_ui) |maybe_ui| {
        const param_ui = maybe_ui orelse continue;
        const idx = mod.getParamIndex(param_ui.name) catch continue;
        const param = mod.params[idx] orelse continue;
        total = total.add(rows(&param, param_ui.control));
    }
    return total;
}

/// Draw every parameter the module exposes, in declaration order.
pub fn drawModule(
    s: *session.Session,
    handle: pie.pipeline.ModuleHandle,
    mod: *const pie.api.Module,
    mode: Mode,
    node_editor: ?*imnodes.Editor,
) void {
    for (mod.params_ui) |maybe_ui| {
        const param_ui = maybe_ui orelse continue;
        const idx = mod.getParamIndex(param_ui.name) catch continue;
        const param = mod.params[idx] orelse continue;
        drawParam(s, handle, &param, param_ui.control, @intCast(idx), mode, node_editor);
    }
}

pub fn drawParam(
    s: *session.Session,
    handle: pie.pipeline.ModuleHandle,
    param: *const pie.api.Param,
    control: ui.Control,
    param_index: u32,
    mode: Mode,
    node_editor: ?*imnodes.Editor,
) void {
    ig.igPushIDInt(@intCast(param_index));
    defer ig.igPopID();

    switch (control) {
        .slider => |slider| drawSlider(s, handle, param, slider, param_index, mode),
        .sliders => |sliders| drawSliders(s, handle, param, sliders, param_index, mode),
        .combo => |combo| drawCombo(s, handle, param, combo, param_index, mode, node_editor),
        .checkbox => drawCheckbox(s, handle, param, param_index),
        .text => drawText(s, handle, param, param_index, mode),
        .readonly => drawReadonly(param),
    }
}

fn drawSlider(
    s: *session.Session,
    handle: pie.pipeline.ModuleHandle,
    param: *const pie.api.Param,
    slider: ui.Slider,
    param_index: u32,
    mode: Mode,
) void {
    var label_buf: [160]u8 = undefined;
    const suffix = slider.suffix orelse "";
    switch (param.desc.typ) {
        .f32 => {
            var value = read(param, f32, 0);
            var format_buf: [32]u8 = undefined;
            const format = std.mem.printSentinel(&format_buf, "%.2f{s}", .{suffix}, 0) catch "%.2f";
            const label = labelZ(&label_buf, param, param_index, mode);
            if (mode == .node) drawName(param);
            if (ig.igSliderFloatEx(label.ptr, &value, slider.min, slider.max, format.ptr, 0)) {
                s.setParam(handle, param.desc.name, f32, value);
            }
        },
        .i32 => {
            var value = read(param, i32, 0);
            const label = labelZ(&label_buf, param, param_index, mode);
            if (mode == .node) drawName(param);
            if (ig.igSliderInt(label.ptr, &value, @intFromFloat(@floor(slider.min)), @intFromFloat(@ceil(slider.max)))) {
                s.setParam(handle, param.desc.name, i32, value);
            }
        },
        else => unreachable,
    }
}

fn drawSliders(
    s: *session.Session,
    handle: pie.pipeline.ModuleHandle,
    param: *const pie.api.Param,
    sliders: ui.Sliders,
    param_index: u32,
    mode: Mode,
) void {
    if (param.desc.typ != .f32) return; // only float arrays are supported for now

    // declared element count, bounded by the storage the param actually has
    const n = @min(sliders.n, @as(usize, param.desc.len));
    if (n == 0 or n > 4) return; // only 2/3/4-element vectors can be committed

    var name_buf: [160]u8 = undefined;
    const name = std.mem.printSentinel(&name_buf, "{s}", .{param.desc.name}, 0) catch return;
    ig.igText("%s", name.ptr);

    var values: [4]f32 = @splat(0);
    for (0..n) |i| values[i] = read(param, f32, i);

    var changed = false;
    for (0..n) |i| {
        const suffix = if (sliders.suffixes) |suffixes| if (i < suffixes.len) suffixes[i] else "" else "";
        var format_buf: [32]u8 = undefined;
        const format = std.mem.printSentinel(&format_buf, "%.3f{s}", .{suffix}, 0) catch "%.3f";

        // per-element label if provided (e.g. "R", "G", "B"), else "[i]"
        const elem_label = if (sliders.labels) |labels| if (i < labels.len) labels[i] else "" else "";
        var id_buf: [64]u8 = undefined;
        const id = switch (mode) {
            .node => std.mem.printSentinel(&id_buf, "##{d}", .{i}, 0) catch return,
            .panel => if (elem_label.len > 0)
                std.mem.printSentinel(&id_buf, "{s}##{d}", .{ elem_label, i }, 0) catch return
            else
                std.mem.printSentinel(&id_buf, "[{d}]##{d}", .{ i, i }, 0) catch return,
        };

        if (ig.igSliderFloatEx(id.ptr, &values[i], sliders.min, sliders.max, format.ptr, 0)) changed = true;
    }

    _ = param_index; // ids are per element and scoped by drawParam's push

    if (changed) {
        switch (n) {
            2 => s.setParam(handle, param.desc.name, [2]f32, values[0..2].*),
            3 => s.setParam(handle, param.desc.name, [3]f32, values[0..3].*),
            4 => s.setParam(handle, param.desc.name, [4]f32, values[0..4].*),
            else => {},
        }
    }
}

fn drawCombo(
    s: *session.Session,
    handle: pie.pipeline.ModuleHandle,
    param: *const pie.api.Param,
    combo: ui.Combo,
    param_index: u32,
    mode: Mode,
    node_editor: ?*imnodes.Editor,
) void {
    if (mode == .node and node_editor != null) {
        drawComboNode(s, handle, param, combo, param_index, node_editor.?);
        return;
    }

    // zero-separated items string, the form imgui wants ("a\x00b\x00\x00")
    var items_buf: [512]u8 = undefined;
    var pos: usize = 0;
    for (combo.items) |item| {
        if (pos + item.len + 1 > items_buf.len) break;
        @memcpy(items_buf[pos..][0..item.len], item);
        pos += item.len;
        items_buf[pos] = 0;
        pos += 1;
    }
    if (pos == 0) return;
    items_buf[pos] = 0;
    const items_z = items_buf[0 .. pos + 1];

    var label_buf: [160]u8 = undefined;
    const label = labelZ(&label_buf, param, param_index, mode);
    if (mode == .node) drawName(param);

    var current: i32 = switch (param.desc.typ) {
        .i32 => read(param, i32, 0),
        .enum_u32 => @intCast(read(param, u32, 0)),
        else => 0,
    };
    if (ig.igCombo(label.ptr, &current, @ptrCast(items_z.ptr))) {
        s.setParam(handle, param.desc.name, u32, @intCast(current));
    }
}

/// Node bodies live in graph space, where an ImGui popup would be laid out
/// with the transformed metrics. Suspend the canvas around the popup so it is
/// submitted at the button's screen rect with normal screen-space input.
fn drawComboNode(
    s: *session.Session,
    handle: pie.pipeline.ModuleHandle,
    param: *const pie.api.Param,
    combo: ui.Combo,
    param_index: u32,
    editor: *imnodes.Editor,
) void {
    drawName(param);

    var current: i32 = switch (param.desc.typ) {
        .i32 => read(param, i32, 0),
        .enum_u32 => @intCast(read(param, u32, 0)),
        else => 0,
    };
    if (current < 0 or current >= @as(i32, @intCast(combo.items.len))) current = 0;
    if (combo.items.len == 0) return;

    var button_buf: [256]u8 = undefined;
    const button = std.mem.printSentinel(
        &button_buf,
        "{s}###param{d}",
        .{ combo.items[@intCast(current)], param_index },
        0,
    ) catch return;
    const width = ig.igCalcItemWidth();
    if (ig.igButtonEx(button.ptr, .{ .x = width, .y = ig.igGetFrameHeight() })) {
        _ = ig.igOpenPopup("##items", 0);
    }

    if (!ig.igIsPopupOpen("##items", 0)) return;

    const item_min = ig.igGetItemRectMin();
    const item_max = ig.igGetItemRectMax();
    const popup_pos = editor.localToScreen(.{ .x = item_min.x, .y = item_max.y });

    editor.suspendCanvas();
    ig.igSetNextWindowPos(.{ .x = popup_pos.x, .y = popup_pos.y }, ig.ImGuiCond_Always);
    if (ig.igBeginPopup("##items", ig.ImGuiWindowFlags_NoMove)) {
        for (combo.items, 0..) |item, i| {
            var item_buf: [256]u8 = undefined;
            const item_z = std.mem.printSentinel(&item_buf, "{s}###item{d}", .{ item, i }, 0) catch continue;
            if (ig.igSelectableEx(item_z.ptr, i == current, 0, .{ .x = 0, .y = 0 })) {
                s.setParam(handle, param.desc.name, u32, @intCast(i));
                ig.igCloseCurrentPopup();
            }
        }
        ig.igEndPopup();
    }
    editor.resumeCanvas();
}

fn drawCheckbox(
    s: *session.Session,
    handle: pie.pipeline.ModuleHandle,
    param: *const pie.api.Param,
    param_index: u32,
) void {
    var label_buf: [160]u8 = undefined;
    const label = visibleLabelZ(&label_buf, param, param_index);
    var value = read(param, i32, 0) != 0;
    if (ig.igCheckbox(label.ptr, &value)) {
        s.setParam(handle, param.desc.name, i32, if (value) 1 else 0);
    }
}

fn drawText(
    s: *session.Session,
    handle: pie.pipeline.ModuleHandle,
    param: *const pie.api.Param,
    param_index: u32,
    mode: Mode,
) void {
    var label_buf: [160]u8 = undefined;
    const label = labelZ(&label_buf, param, param_index, mode);
    if (mode == .node) drawName(param);

    var buf: [max_str_bytes]u8 = @splat(0);
    const current = readStr(param);
    const n = @min(current.len, buf.len - 1);
    @memcpy(buf[0..n], current[0..n]);

    if (ig.igInputText(label.ptr, &buf, buf.len, ig.ImGuiInputTextFlags_None)) {
        const text = std.mem.sliceTo(&buf, 0);
        s.setParam(handle, param.desc.name, []const u8, text);
    }
}

fn drawReadonly(param: *const pie.api.Param) void {
    var buf: [384]u8 = undefined;
    const name = param.desc.name;
    const text = switch (param.desc.typ) {
        .f32 => std.mem.printSentinel(&buf, "{s}: {d:.2}", .{ name, read(param, f32, 0) }, 0) catch return,
        .i32 => std.mem.printSentinel(&buf, "{s}: {d}", .{ name, read(param, i32, 0) }, 0) catch return,
        .str => std.mem.printSentinel(&buf, "{s}: {s}", .{ name, readStr(param) }, 0) catch return,
        .enum_u32 => std.mem.printSentinel(&buf, "{s}: {d}", .{ name, read(param, u32, 0) }, 0) catch return,
    };
    ig.igText("%s", text.ptr);
}

// ------------------------------------------------------------------
// helpers
// ------------------------------------------------------------------

/// Name as its own row, used by node bodies above the widget.
fn drawName(param: *const pie.api.Param) void {
    var buf: [160]u8 = undefined;
    const name = std.mem.printSentinel(&buf, "{s}", .{param.desc.name}, 0) catch return;
    ig.igText("%s", name.ptr);
}

/// Panel style: `"{name}##{param_index}"`, the label carries the visible name.
fn visibleLabelZ(buf: []u8, param: *const pie.api.Param, param_index: u32) [:0]const u8 {
    return std.mem.printSentinel(buf, "{s}##{d}", .{ param.desc.name, param_index }, 0) catch "";
}

/// Node style hides the label; the name is drawn as a separate row.
fn labelZ(buf: []u8, param: *const pie.api.Param, param_index: u32, mode: Mode) [:0]const u8 {
    return switch (mode) {
        .panel => visibleLabelZ(buf, param, param_index),
        .node => std.mem.printSentinel(buf, "##{d}", .{param_index}, 0) catch "",
    };
}

// ------------------------------------------------------------------
// reading live values out of the parameter's bytes
// ------------------------------------------------------------------

fn read(param: *const pie.api.Param, T: type, index: usize) T {
    const offset = index * @sizeOf(T);
    if (offset + @sizeOf(T) > param.bytes.len) return undefined;
    return std.mem.bytesToValue(T, param.bytes[offset..][0..@sizeOf(T)]);
}

fn readStr(param: *const pie.api.Param) []const u8 {
    return std.mem.sliceTo(param.bytes, 0);
}
