//! Renders one collapsible section per module in the live pipeline.
//!
//! The module list comes from the session's pipeline pool; each parameter's
//! descriptor and UI hint are the engine's own `ui.zig` types, read through
//! live `Param.bytes`. Edits go straight to the session. The widgets
//! themselves live in `param_controls.zig`, which node bodies share.

const std = @import("std");
const ig = @import("cimgui");
const session = @import("session");
const pie = @import("pie");
const param_controls = @import("param_controls.zig");

pub const ModulesPanel = struct {
    /// Draw the pipeline modules pinned to `rect` (imgui logical units). The
    /// darkroom owns the panel's placement in the split layout, so the window
    /// is fixed in place and has no title bar of its own.
    pub fn draw(s: *session.Session, rect: session.Rect) void {
        // no `MenuBar` flag: it reserves a menu-bar strip we never draw into,
        // which shows up as a blank band under the title bar.
        const flags = ig.ImGuiWindowFlags_NoTitleBar |
            ig.ImGuiWindowFlags_NoResize |
            ig.ImGuiWindowFlags_NoMove |
            ig.ImGuiWindowFlags_NoBringToFrontOnFocus |
            ig.ImGuiWindowFlags_NoSavedSettings;
        ig.igSetNextWindowPos(.{ .x = rect.x, .y = rect.y }, ig.ImGuiCond_Always);
        ig.igSetNextWindowSize(.{ .x = rect.w, .y = rect.h }, ig.ImGuiCond_Always);
        if (!ig.igBegin("Modules", null, flags)) {
            ig.igEnd();
            return;
        }
        defer ig.igEnd();

        ig.igText("pipeline modules");
        ig.igSeparator();

        var index: usize = 0;
        var it = s.pipeline.module_pool.liveHandles();
        while (it.next()) |handle| {
            const mod = s.pipeline.module_pool.getPtr(handle) catch continue;
            drawModule(s, handle, mod, index);
            index += 1;
        }
    }

    fn drawModule(
        s: *session.Session,
        handle: pie.pipeline.ModuleHandle,
        mod: *pie.api.Module,
        module_index: usize,
    ) void {
        ig.igPushIDInt(@intCast(module_index));
        defer ig.igPopID();

        var header_buf: [160]u8 = undefined;
        const header = std.mem.printSentinel(&header_buf, "{s}##{d}", .{ mod.name, module_index }, 0) catch return;

        const open = ig.igCollapsingHeader(
            header.ptr,
            ig.ImGuiTreeNodeFlags_OpenOnArrow | ig.ImGuiTreeNodeFlags_OpenOnDoubleClick | ig.ImGuiTreeNodeFlags_DefaultOpen,
        );
        if (!open) return;

        ig.igIndentEx(8.0);
        defer ig.igUnindentEx(8.0);

        param_controls.drawModule(s, handle, mod, .panel, null);
    }
};
