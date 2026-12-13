const api = @import("../module_api.zig");
const std = @import("std");
const slog = std.log.scoped(.@"o-display");

pub const def: api.ModuleDef = .{
    .desc = .{
        .name = "o-display",
        .type = .sink,
        .params = &.{},
        .params_ui = &.{},
        .sockets = &.{
            .{
                .name = "input",
                .access = .sink,
                .resource = .{ .texture = .rgba },
                .datatype = .f16,
                .color_profile = .any,
            },
        },
    },
    .createNodes = createNodes,
    .writeSink = writeSink,
};

pub fn writeSink(
    allocator: std.mem.Allocator,
    io: std.Io,
    pipe: api.PipelineHandle,
    mod: api.ModuleHandle,
    mapped: *anyopaque,
) !void {
    _ = allocator;
    _ = io;
    _ = pipe;
    _ = mod;
    _ = mapped;
}

pub fn createNodes(pipe: api.PipelineHandle, mod: api.ModuleHandle) !void {
    const node = try api.addNode(pipe, mod, .{
        .type = .sink,
        .name = "o-display",
        .sockets = &.{
            try api.copyModSocket(def.desc, "input"),
        },
    });
    try api.inheritSocket(pipe, mod, "input", node, "input");
}
